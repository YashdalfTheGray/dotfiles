# Triaging a Linux Machine That Won't Boot

Get into a broken machine from a live CD, work on it from your laptop, and find out whether the drive, the filesystem, or the OS is the problem.

**Use this when** a machine stops at an `(initramfs)` or `grub>` prompt, boots to a blank screen or a half-loaded desktop, or answers every command with `Input/output error`.

**From step 2 on, run all of this from an Ubuntu live CD.** You'll need to be at the machine until step 3, and a keyboard is enough. After that you can do the rest over SSH.

**Don't run `fsck` until step 4 says the drive is healthy**, even if the machine tells you to. Repairing a filesystem on a dying drive can lose files that you could've copied off.

## What you need

- An Ubuntu live USB. One with persistence is better, since your tools and SSH setup survive a reboot.
- A keyboard and screen on the broken machine.
- Another computer on the same network.
- A different drive for backups.

## If you're an agent

**Never run these commands yourself.** Instruct the user to do each step, and confirm the result with them before you give them the next one.

- Give the user one step at a time, with their values filled in, and ask them to paste the output. Until step 3 is done they can only type what they see, so keep commands short and ask for photos.
- Compare the output to "What to expect". If it doesn't match, use "If it goes wrong" before moving on.
- Before step 6, have the user confirm which partition it is, that step 4 found a healthy drive, and that the backup from step 5 exists.
- This applies to every command here, including the read-only ones, and even if you have access to the machine.

## 1. See how far it gets

**Do this**

Write down exactly what's on the screen, or take a photo. Then try to get a shell.

1. Press Ctrl+Alt+F3 for a text console. If it's blank, try F4 and F5. F1 or F2 gets you back to the desktop.
1. If the desktop is up, try Ctrl+Alt+T for a terminal, or Alt+F2 to run a single command.
1. If you get a shell, run

   ```bash
   df -h /
   systemctl --failed
   sudo dmesg --level=err,warn | tail -30
   ```

**What to expect**

One of these.

| What you see | What it probably is | Go to |
| --- | --- | --- |
| `Input/output error` from commands or apps | The drive or its cable | Step 2 |
| `(initramfs)` prompt asking for a manual `fsck` | The filesystem, maybe because of the drive | Step 2 |
| `I/O error`, `UNC`, or `ata` errors in `dmesg` | The drive or its cable | Step 2 |
| `grub>` or `grub rescue>` prompt | The bootloader, or a missing drive | Step 2 |
| Blank screen or half-loaded desktop, no shell | Can't tell yet | Step 2 |
| `df` shows `/` at 100% | A full drive | Free up space with `sudo apt clean` and `sudo journalctl --vacuum-size=100M`, then reboot |
| A shell that works, with failed services and no I/O errors | The OS or one service | Look at `journalctl -b -u <service>` and fix it from there |

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| Nothing responds | Check whether Caps Lock toggles its light. If it does, the kernel is still running and only the screen or desktop is stuck. |
| The screen is off or shows nothing, not even the BIOS | This isn't a Linux problem. Check the power, monitor cable, memory, and graphics card. |
| The drive isn't in the BIOS at all | Power off, reseat its cables, and try another port. If it's still missing, the drive is probably dead. |

## 2. Boot the live CD

**Do this**

1. Shut the machine down as gently as it'll let you. Try Ctrl+Alt+Delete or a short press of the power button. At an `(initramfs)` prompt, run `poweroff -f`. Hold the power button only if nothing else works.
1. Plug in the live USB, turn the machine on, and keep tapping the boot menu key. It's usually F12, but it's F8 on ASUS, F9 on HP, and F11 on MSI.
1. Pick the USB drive, then **Try or Install Ubuntu**, then **Try Ubuntu**. Tab, the arrow keys, and Enter are enough to get through it.
1. Press Ctrl+Alt+T to open a terminal.

**What to expect**

A working desktop and a terminal. **Don't start the installer**, and don't open the internal drives in the file manager, since that mounts them.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The USB isn't in the boot menu | Try another port, and turn off Fast Boot in the BIOS |
| The screen goes blank | Boot again and pick the safe graphics entry |
| The live CD has I/O errors too | Try another USB stick. If they keep coming, the problem is the machine and not the drive. |

## 3. Get in from your laptop

**Do this**

On the broken machine, run

```bash
sudo apt update
sudo apt install -y openssh-server smartmontools tmux
sudo passwd ubuntu
sudo systemctl enable --now ssh
sudo systemctl mask --runtime sleep.target suspend.target hibernate.target hybrid-sleep.target
hostname -I
```

Then, from your laptop, connect to the first address it printed.

```bash
ssh ubuntu@192.168.1.100
```

Start `tmux new -s triage` once you're in, so that a dropped connection doesn't stop what you're doing.

**What to expect**

A prompt that says `ubuntu@ubuntu`. You can leave the machine alone now, and it won't go to sleep.

To check whether your changes will survive a reboot, run `findmnt /cow`. If the source is a partition, they will. If it's `tmpfs`, they're in memory and you'll do this step again after every reboot.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `apt` says it can't get a lock | Something else is installing. Wait for it to finish, and don't delete the lock file. |
| `apt` fails on `kdump-tools` or a kernel package | This happens if you run `apt upgrade`, since a live CD can't upgrade its own kernel. Run `sudo chmod -x /etc/kernel/postinst.d/kdump-tools`, then `sudo dpkg --configure -a`, and install again. |
| It asks what to do about a changed config file | Keep the local version, which is the default |
| There's no network | Plug in a cable, or connect to Wi-Fi with `nmtui` |
| `Connection refused` | Run `sudo ss -ltnp \| grep ':22 '`. If it prints nothing, start SSH again. |
| `Connection timed out` | Make sure that both machines are on the same network and that you aren't using an old Tailscale address |
| `Permission denied` after a reboot | The live CD may have reset the password. Run `sudo passwd ubuntu` at the machine. |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | That's expected if this address used to be the normal OS. Run `ssh-keygen -R <address>` on your laptop. |

## 4. Check the drive

**Do this**

Find the drive that the broken OS is on.

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MODEL,SERIAL,MOUNTPOINTS
ls -l /dev/disk/by-id/ | grep -v -- -part
```

Fill this in, then check its health. This only reads from the drive.

```bash
DRIVE=/dev/disk/by-id/REPLACE_ME   # the whole drive, not a -partN
sudo smartctl -x "$DRIVE" | less
sudo dmesg | grep -iE 'i/o error|ata[0-9]|nvme' | tail -30
```

**What to expect**

Ignore the overall `PASSED`, since failing drives often say it too. The drive is healthy if all of these are true.

| Look at | Healthy |
| --- | --- |
| `Uncorrectable_Error_Cnt`, `Offline_Uncorrectable`, `Media and Data Integrity Errors` | 0 |
| `Reallocated_Sector_Ct`, `Current_Pending_Sector` | 0 |
| Error log | No recent errors, going by `Power_On_Hours` |
| `dmesg` | No I/O errors for this drive |

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| Any of those isn't healthy, and it's an SSD | Stop here and go to [Validating a Suspect SSD](20261225-validating-suspect-ssds.md). Start with its backup step. |
| Any of those isn't healthy, and it's a hard drive | Stop here. Image it with `ddrescue`, using step 3 of the SSD runbook, then replace it. |
| Only `CRC_Error_Count` is high | Power off, swap the SATA cable, and check whether it keeps climbing |
| The drive isn't listed | Power off and reseat its cables. If it's still missing, it's dead or needs a recovery service. |

## 5. Look around and back it up

**Do this**

Mount the broken OS read-only. `noload` stops ext4 from replaying its journal, which would write to the drive.

```bash
ROOT=/dev/disk/by-uuid/REPLACE_ME      # the root partition, from: lsblk -f
BACKUP=/mnt/backup/boot-triage         # on a different, mounted drive
sudo mkdir -p /mnt/broken "$BACKUP"
findmnt -T "$BACKUP"
sudo mount -o ro,noload "$ROOT" /mnt/broken
```

Find out what the machine was, and what it was complaining about.

```bash
cat /mnt/broken/etc/os-release /mnt/broken/etc/hostname
df -h /mnt/broken
sudo ls /mnt/broken/home /mnt/broken/etc/systemd/system /mnt/broken/var/spool/cron/crontabs
sudo ls /mnt/broken/var/lib/docker/volumes
sudo journalctl -D /mnt/broken/var/log/journal -p err -n 50 --no-pager
```

Copy off the config and personal files, and check that the archive is good.

```bash
sudo tar -C /mnt/broken --acls --xattrs -czpf "$BACKUP/files.tar.gz" etc home root
sudo gzip -t "$BACKUP/files.tar.gz" && echo "Archive OK"
sudo ls -lh "$BACKUP"
sudo umount /mnt/broken
```

Add other folders to the `tar` command if the machine kept data somewhere else, like `var/lib/docker/volumes` or `srv`. The archive has SSH keys and other secrets in it, so keep it somewhere private.

**What to expect**

`findmnt` shows a different drive from the broken one. You can see the files, `tar` finishes without read errors, and you get `Archive OK`.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `findmnt` shows `/cow`, `/`, or the broken drive | Your backup drive isn't mounted. Mount it and run this step again. |
| `No such file or directory` for Docker or cron | The machine doesn't use them, so ignore it |
| The mount fails with `crypto_LUKS` | Run `sudo cryptsetup open --readonly "$ROOT" broken`, then use `/dev/mapper/broken` as `ROOT`. Run `sudo cryptsetup close broken` before step 6 and open it again without `--readonly`. |
| The mount fails with `LVM2_member` | Run `sudo vgchange -ay`, then use the root volume from `lsblk` as `ROOT` |
| The mount says `bad superblock` or `Structure needs cleaning` | The filesystem is damaged. Image the whole drive first with step 3 of the [SSD runbook](20261225-validating-suspect-ssds.md), then go to step 6. |
| `tar` hits `Input/output error` | Go back to step 4, because the drive isn't healthy after all |

## 6. Fix it

**Only do this if step 4 found a healthy drive and you have a backup.** Pick the one that matches what you've seen.

### The filesystem is damaged

**Do this**

Check it without changing anything, and then repair it. This is for ext4, which is what Ubuntu uses by default.

```bash
sudo e2fsck -fn "$ROOT"
```

```bash
sudo e2fsck -f "$ROOT"
sudo e2fsck -f "$ROOT"
```

**What to expect:** the first command lists the problems and changes nothing. The second asks about each fix, and you can press `a` to say yes to all of them. The last one finds nothing left to fix.

### The bootloader or an upgrade is broken

**Do this**

Mount the OS for real and run the repairs from inside it.

```bash
EFI=/dev/disk/by-uuid/REPLACE_ME   # the small vfat partition on the same drive
sudo mount "$ROOT" /mnt/broken
sudo mount "$EFI" /mnt/broken/boot/efi
for d in dev dev/pts proc sys run; do sudo mount --bind "/$d" "/mnt/broken/$d"; done
sudo chroot /mnt/broken
```

```bash
dpkg --configure -a
apt install -f
update-initramfs -u -k all
update-grub
exit
```

```bash
sudo umount -R /mnt/broken
```

**What to expect:** each command finishes without errors, and `update-grub` lists at least one Linux image.

### The drive is full

**Do this**

```bash
sudo mount "$ROOT" /mnt/broken
sudo du -xh --max-depth=3 /mnt/broken | sort -h | tail -20
sudo journalctl -D /mnt/broken/var/log/journal --vacuum-size=100M
sudo rm -f /mnt/broken/var/cache/apt/archives/*.deb
df -h /mnt/broken
sudo umount /mnt/broken
```

**What to expect:** `du` shows you what's taking up the space, and `df` shows at least a few GB free afterward.

### If it goes wrong

| Problem | What to do |
| --- | --- |
| `e2fsck` says the filesystem is in use | Unmount it first. Never force it. |
| `e2fsck` can't find a valid superblock | Run `sudo dumpe2fs "$ROOT" \| grep -i superblock`, or `sudo mke2fs -n "$ROOT"` if that fails. **The `-n` matters, since without it that erases the partition.** Then run `sudo e2fsck -b <number> "$ROOT"` with one of the backups it lists. |
| `e2fsck` hits I/O errors | Stop and go back to step 4 |
| It keeps finding new problems every time | Stop. The drive, cable, or memory is corrupting data. Run a memory test before you trust the machine. |
| The filesystem isn't ext4 | Use its own tool, like `xfs_repair`. For Btrfs, read its docs first, since `btrfs check --repair` can make things worse. |
| There's no `/boot/efi` folder | The machine boots in legacy mode. Skip the `EFI` line, and run `grub-install` on the whole drive before `update-grub`. |
| None of it works | Reinstall the OS, and restore what you need from the backup |

## 7. Boot it and check

**Do this**

Run `sudo systemctl poweroff -i`, unplug the live USB, and start the machine normally. Then run

```bash
systemctl --failed
journalctl -b -p err --no-pager | tail -30
df -h /
sudo smartctl -x /dev/disk/by-id/REPLACE_ME | grep -iE 'uncorrect|realloc|pending|integrity'
```

**What to expect**

It boots to a login, nothing important is in the failed list, and the drive's error counts are the same as in step 4. Check them again in a few days.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| It stops in the same place | Boot the live CD again and compare the errors to what you wrote down in step 1 |
| It boots, then breaks again within days | Treat the drive as failing, even if it looks healthy. Back it up and replace it. |
| You can't SSH in like you used to | Check `systemctl status ssh` and `tailscale status` at the machine |

## References

- [e2fsck manual](https://manpages.ubuntu.com/manpages/noble/man8/e2fsck.8.html)
- [smartctl manual](https://www.smartmontools.org/browser/trunk/smartmontools/smartctl.8.in)
