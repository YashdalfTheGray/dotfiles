# Building an Internal Recovery Partition

Put a bootable Ubuntu live environment on a drive inside the machine, so that you can fix it without a USB stick.

**Use this when** you want to be able to repair a machine that you aren't always sitting in front of, or you want your USB stick back.

**Run all of this from an Ubuntu live CD**, at the keyboard or over SSH. You'll need to be at the machine for step 7.

**This shrinks an existing partition.** Its files should survive, but back them up first, since a power cut at the wrong time can lose them.

**Boot testing is yet to come.** Steps 7 to 9 haven't been tested on a real machine, so keep your live USB until you've booted from the internal drive.

## How it works

You take 64 GiB off the end of an existing partition and split it in two.

| Partition | Size | Format | What it's for |
| --- | --- | --- | --- |
| `recovery-boot` | 16 GiB | FAT32 | A copy of the live CD and its UEFI bootloader |
| `recovery-data` | 48 GiB | ext4, labeled `writable` | Everything you change or install, so that it survives a reboot |

Casper is the part of the live CD that sets up the filesystem at boot. It looks for a partition labeled `writable`, or `casper-rw` if there isn't one, and saves your changes there.

## What you need

- An Ubuntu live USB, booted on the machine.
- A drive to put this on that uses GPT, and whose last partition is NTFS with at least 64 GiB free. Don't use the drive your main OS is on, since the point is to survive that one dying.
- A different drive for backups.
- A machine that can boot in UEFI mode.

## If you're an agent

**Never run these commands yourself.** Instruct the user to do each step, and confirm the result with them before you give them the next one.

- Give the user one step at a time, with their values filled in, and ask them to paste the output.
- Compare the output to "What to expect". If it doesn't match, use "If it goes wrong" before moving on.
- Before steps 3, 4, and 5, have the user confirm the drive's model, serial number, and size, and that the backup from step 2 exists. Confirming an earlier step doesn't count.
- This applies to every command here, including the read-only ones, and even if you have access to the machine.

## Rules

- Use the `/dev/disk/by-id/` path, never `/dev/sdX`. Those names can change after a reboot.
- If `check_disk` says `STOP`, stop. Fix the variables, not the check.
- Don't reboot or mount the partition between steps 3 and 4. The filesystem and the partition table don't match until step 4 is done.

## 1. Pick the drive

**Do this**

```bash
sudo apt update
sudo apt install -y ntfs-3g dosfstools rsync tmux grub-common efibootmgr
tmux new -s recovery
```

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MODEL,SERIAL,MOUNTPOINTS
ls -l /dev/disk/by-id/ | grep -v -- -part
```

Fill these in. You'll need to set them again in every new shell.

```bash
DISK=/dev/disk/by-id/ata-REPLACE_ME   # the whole drive, not a -partN
SERIAL=REPLACE_ME                     # from lsblk, for this drive
NUM=2                                 # number of the partition to shrink
BACKUP=/mnt/backup/recovery-build     # on a different, mounted drive
PART="${DISK}-part${NUM}"
```

Then define the safety check and run it.

```bash
check_disk() {
  [[ -b "$DISK" && -b "$PART" ]] || { echo "STOP: $DISK or $PART is missing"; return 1; }
  [[ "$(lsblk -dn -o TYPE "$DISK")" == "disk" ]] || { echo "STOP: not a whole drive"; return 1; }
  [[ "$(lsblk -dn -o SERIAL "$DISK")" == "$SERIAL" ]] || { echo "STOP: serial doesn't match"; return 1; }
  [[ "$(lsblk -dn -o PTTYPE "$DISK")" == "gpt" ]] || { echo "STOP: drive isn't GPT"; return 1; }
  if lsblk -nr -o MOUNTPOINTS "$DISK" | grep -q '[^[:space:]]'; then
    echo "STOP: something on this drive is mounted"; return 1
  fi
  echo "OK: $(lsblk -dn -o MODEL,SERIAL,SIZE "$DISK"), shrinking $(lsblk -dn -o SIZE,FSTYPE,LABEL "$PART")"
}
check_disk
```

**What to expect**

`OK:` with the drive you mean to use and the partition you mean to shrink.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| Something is mounted | Unmount it with `sudo umount` |
| The drive isn't GPT | Pick another drive. Converting it is a separate job. |
| The partition is ext4 | You can still do this. Back up the files in step 2 with `rsync` instead of `ntfsclone`, and use the ext4 commands in step 3. |
| The partition is BitLocker, LVM, RAID, or ZFS | Pick another drive |

## 2. Back it up and plan the layout

**Do this**

Save the partition table and the filesystem. `ntfsclone` only saves the space that's in use.

```bash
sudo mkdir -p "$BACKUP"
findmnt -T "$BACKUP"
check_disk && sudo sfdisk --dump "$DISK" | sudo tee "$BACKUP/partitions.before"
sudo ntfsclone --save-image --output "$BACKUP/partition.ntfsclone" "$PART"
sudo ls -lh "$BACKUP"
```

Then work out where everything goes. This only does math, it doesn't change the drive.

```bash
BOOT_GIB=16
DATA_GIB=48
SECTOR=$(sed -n 's/^sector-size: //p' "$BACKUP/partitions.before")
read -r START SIZE < <(sed -nE "s/.*[^0-9]${NUM} : start= *([0-9]+), size= *([0-9]+),.*/\1 \2/p" "$BACKUP/partitions.before")
MIB=$((1048576 / SECTOR))
END=$(((START + SIZE) / MIB * MIB))
DATA_START=$((END - DATA_GIB * 1024 * MIB))
BOOT_START=$((DATA_START - BOOT_GIB * 1024 * MIB))
NEW_SIZE=$((BOOT_START - START))
FS_MIB=$((NEW_SIZE / MIB - 1))
LAST=$(sed -nE 's/.* : start= *([0-9]+),.*/\1/p' "$BACKUP/partitions.before" | sort -n | tail -1)
[[ "$LAST" == "$START" ]] && echo "OK: partition $NUM is last" || echo "STOP: partition $NUM isn't the last one"
echo "partition: $((SIZE / MIB)) MiB -> $((NEW_SIZE / MIB)) MiB, filesystem: $FS_MIB MiB"
```

**What to expect**

- `findmnt` shows a different drive from the one you're changing.
- Both backup files exist and aren't empty.
- `OK: partition N is last`, and a new size that's 65536 MiB smaller, give or take 1.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `findmnt` shows `/cow`, `/`, or the drive you're changing | Your backup drive isn't mounted. Mount it and run this step again. |
| `ntfsclone` says the volume is dirty or hibernated | Boot Windows, turn off Fast Startup, run `chkdsk /f` on the partition, and shut down fully. Then start again from step 1. |
| The partition isn't the last one | Stop, since the math only works for the last partition. Pick another partition or drive. |
| The new size is negative or tiny | The partition is too small. Pick another one, or lower `DATA_GIB`. Keep `BOOT_GIB` at 16. |

## 3. Shrink the filesystem

**Do this**

Try it without changing anything first.

```bash
check_disk && sudo ntfsresize --no-action --size "${FS_MIB}Mi" "$PART"
```

If that ends with `The read-only test run ended successfully`, do it for real and answer `y`.

```bash
check_disk && sudo ntfsresize --size "${FS_MIB}Mi" "$PART"
```

For ext4, use `sudo e2fsck -f "$PART"` and then `sudo resize2fs "$PART" "${FS_MIB}M"` instead.

**What to expect**

`Successfully resized NTFS on device`. It then tells you to shrink the partition too, which is step 4. The filesystem is 1 MiB smaller than the partition will be, as a safety margin.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The test run says there isn't enough space | Delete files, or lower `DATA_GIB` and redo the math in step 2 |
| It says the filesystem is inconsistent or dirty | Run `chkdsk /f` from Windows. Don't force it. |
| It got interrupted | Don't go on. Restore the filesystem with `sudo ntfsclone --restore-image --overwrite "$PART" "$BACKUP/partition.ntfsclone"`, then start this step again. |

## 4. Change the partition table

**Do this**

Build the new table from the old one, so that the existing partitions keep their IDs.

```bash
{
  sed -E "s/(start= *${START}, size= *)${SIZE},/\1${NEW_SIZE},/" "$BACKUP/partitions.before"
  echo "start=${BOOT_START}, size=$((BOOT_GIB * 1024 * MIB)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"recovery-boot\""
  echo "start=${DATA_START}, size=$((DATA_GIB * 1024 * MIB)), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name=\"recovery-data\""
} > /tmp/partitions.after
check_disk && sudo sfdisk --no-act --wipe never --wipe-partitions never "$DISK" < /tmp/partitions.after
```

If the `New situation` looks right, write it.

```bash
check_disk && sudo sfdisk --dump "$DISK" | sudo cmp - "$BACKUP/partitions.before" &&
  sudo sfdisk --lock=yes --wipe never --wipe-partitions never "$DISK" < /tmp/partitions.after
sudo udevadm settle
sudo sfdisk --verify "$DISK"
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL "$DISK"
```

**What to expect**

- The dry run ends with `The partition table is unchanged (--no-act)`.
- Your existing partitions start where they did before, and only the one you shrank has a new size.
- The real run ends with `Syncing disks`, and `--verify` says `No errors detected`.
- `lsblk` shows `recovery-boot` and `recovery-data` with no filesystem on them yet.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `Partition 1 does not start on physical sector boundary` | Ignore it if it's about a partition you already had |
| `cmp` says the files differ | The table changed since your backup. Stop and start again from step 2. |
| `This disk is currently in use` | Unmount everything on it and try again |
| The new table is wrong | Put the old one back with `sudo sfdisk --wipe never "$DISK" < "$BACKUP/partitions.before"` |

## 5. Copy the live CD over

**Do this**

Format the two new partitions. **Check that `lsblk` lists only the two new ones, both on the right drive, before you run the `mkfs` commands.**

```bash
BOOT=/dev/disk/by-partlabel/recovery-boot
DATA=/dev/disk/by-partlabel/recovery-data
lsblk -o NAME,PKNAME,SIZE,FSTYPE,PARTLABEL "$BOOT" "$DATA"
```

```bash
sudo mkfs.fat -F 32 -n RECOVERY "$BOOT"
sudo mkfs.ext4 -m 0 -L writable "$DATA"
sudo udevadm settle
```

Copy the live CD, then compare the two.

```bash
sudo mkdir -p /mnt/recovery
sudo mount "$BOOT" /mnt/recovery
mountpoint -q /mnt/recovery && sudo rsync -r --info=progress2 /cdrom/ /mnt/recovery/
sync
sudo rsync -rcni /cdrom/ /mnt/recovery/
ls /mnt/recovery/EFI/boot/ /mnt/recovery/casper/{vmlinuz,initrd}
```

**What to expect**

The second `rsync` prints no file names, which means everything matches. The last command lists `bootx64.efi`, `grubx64.efi`, `vmlinuz`, and `initrd`.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `lsblk` shows a filesystem on either partition, or the wrong drive | Stop. You're looking at a different partition with the same name. |
| `skipping non-regular file` | Ignore it. FAT32 can't store links, and you don't need them to boot. |
| `File too large` | FAT32 stops at 4 GiB per file. Use a live CD whose files in `/cdrom/casper` are all smaller than that. |
| The second `rsync` lists files | Run the copy again. If it keeps happening, check the health of both drives. |

## 6. Set up the boot menu

**Do this**

```bash
BOOT_UUID=$(lsblk -dn -o UUID "$BOOT")
echo "$BOOT_UUID"
sudo cp /mnt/recovery/boot/grub/grub.cfg /mnt/recovery/boot/grub/grub.cfg.original
sudo tee /mnt/recovery/boot/grub/grub.cfg >/dev/null <<EOF
set default=0
set timeout=10
set timeout_style=menu

search --no-floppy --fs-uuid --set=root ${BOOT_UUID}
loadfont unicode

menuentry "Recovery" {
    set gfxpayload=keep
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} persistent quiet splash ---
    initrd /casper/initrd
}

menuentry "Recovery (clean session)" {
    set gfxpayload=keep
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} nopersistent quiet splash ---
    initrd /casper/initrd
}

menuentry "Recovery (safe graphics)" {
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} persistent nomodeset ---
    initrd /casper/initrd
}

if [ "\$grub_platform" = "efi" ]; then
    menuentry "UEFI Firmware Settings" {
        fwsetup
    }
fi
EOF
sudo grub-script-check /mnt/recovery/boot/grub/grub.cfg && echo "GRUB syntax OK"
grep -c "$BOOT_UUID" /mnt/recovery/boot/grub/grub.cfg
```

**What to expect**

An ID like `1234-ABCD`, then `GRUB syntax OK`, then `4`.

| Menu entry | When to use it |
| --- | --- |
| Recovery | Normally. Your tools and settings are there. |
| Recovery (clean session) | When something you installed broke the normal one. Nothing you do is saved. |
| Recovery (safe graphics) | When the screen is blank or garbled |

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The ID is empty | Run `sudo udevadm settle` and try again |
| `grub-script-check` reports an error | Run the whole block again, and make sure that `EOF` is at the start of its line |

## 7. Boot it

**Note** - Boot testing is yet to come for this step and everything after it.

**Do this**

1. Shut down cleanly.

   ```bash
   sync
   sudo umount /mnt/recovery
   sudo systemctl poweroff -i
   ```

1. Unplug the live USB. This matters because the bootloader can pick the USB stick's menu over the internal one.
1. Turn the machine on and open its one-time boot menu, usually F8, F11, or F12.
1. Pick the `UEFI:` entry for the drive, and then `Recovery`.
1. Open a terminal and run

   ```bash
   test -d /sys/firmware/efi && echo "UEFI boot"
   findmnt -no SOURCE /cdrom
   lsblk -o NAME,SIZE,PARTLABEL,LABEL,MOUNTPOINTS
   ```

**What to expect**

`UEFI boot`, with `recovery-boot` mounted at `/cdrom` and `recovery-data` in use, usually at `/cow`.

To check that changes are saved, run `touch ~/it-works`, reboot into `Recovery` again, and look for the file.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| There's no `UEFI:` entry for the drive | Turn off CSM or legacy boot in the BIOS and look again. If it's still missing, boot the live USB in UEFI mode and do step 9 from there, then pick `Recovery` from the boot menu. |
| Secure Boot blocks it | Run step 5's copy again. If it still won't boot, turn off Secure Boot. |
| You get a `grub>` prompt | Run `search --file --set=root /casper/vmlinuz`, then `configfile /boot/grub/grub.cfg` |
| It can't find the live filesystem | Boot the live USB and check that the ID in `grub.cfg` matches `lsblk -o NAME,UUID,PARTLABEL` |
| It boots, but nothing is saved | Check that `recovery-data` is labeled `writable`. If not, boot the live USB and run `sudo e2label /dev/disk/by-partlabel/recovery-data writable`. |

## 8. Set it up for remote access

**Do this**

In the `Recovery` session, at the machine's keyboard, install what you need and add your SSH key.

```bash
sudo apt update
sudo apt install -y openssh-server smartmontools gddrescue fio tmux ntfs-3g efibootmgr
sudo systemctl enable --now ssh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
nano ~/.ssh/authorized_keys   # paste your public key
chmod 600 ~/.ssh/authorized_keys
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

If you use Tailscale, give the recovery environment its own name so that it doesn't clash with the main OS.

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up --hostname=REPLACE_ME-recovery
```

Reboot into `Recovery` and connect from another machine with `ssh ubuntu@<address>`.

**What to expect**

You can log in with your key after a reboot, without touching the machine's keyboard.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| It asks for a password, or rejects it | The live CD can reset the password at every boot, so use a key. Check that yours is in `~/.ssh/authorized_keys`. |
| The connection is refused | Run `systemctl status ssh` at the keyboard |
| `apt` fails on a kernel or `kdump` package | Don't run `apt upgrade` in here, since a live CD can't upgrade its own kernel. Install only what you need, and rebuild from a newer live CD when you want newer versions. |
| Something you installed broke it | Boot the clean session, and see [Appendix A](#appendix-a-starting-over-or-removing-it) |

## 9. Boot into recovery remotely

**Do this**

From any Linux system on the machine that booted in UEFI mode, add a boot entry. You only need to do this once. This doesn't change what the machine boots by default.

```bash
BOOT=/dev/disk/by-partlabel/recovery-boot
sudo efibootmgr --create-only \
  --disk "/dev/$(lsblk -dn -o PKNAME "$BOOT")" \
  --part "$(cat "/sys/class/block/$(basename "$(readlink -f "$BOOT")")/partition")" \
  --label "Recovery" \
  --loader '\EFI\boot\bootx64.efi'
```

Then, whenever you want to boot into recovery once, find the number on the `Recovery` line and use it here.

```bash
sudo efibootmgr | grep Recovery
sudo efibootmgr --bootnext 0000   # the 4 digits after "Boot"
sudo reboot
```

**What to expect**

The machine restarts into recovery. The next reboot after that goes back to the normal OS.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `EFI variables are not supported on this system` | The OS you're in booted in legacy mode. Boot in UEFI mode first. |
| It boots the normal OS anyway | Some BIOSes ignore or erase the entry. Use the one-time boot menu at the machine. |
| The normal OS won't start at all | This can't help you remotely, since you need a running OS to ask for it. Put `Recovery` after the main OS in the BIOS boot order so that it's the fallback. |

## Things to know once it's there

- **Your live USB will use the internal partition's saved changes** when you boot it on this machine, because `writable` wins over `casper-rw`. To avoid that, press `e` on its boot menu and replace `persistent` with `nopersistent`.
- **Don't pick this drive when you install an OS**, unless you choose the partitions by hand. "Erase disk" would erase recovery too.
- **It dies with the drive it's on.** Keep a live USB around.

## Appendix A: Starting over or removing it

### Reset your changes

Do this from the clean session. It erases everything you installed or saved in recovery and leaves the live CD alone.

```bash
lsblk -o NAME,SIZE,LABEL,PARTLABEL,MOUNTPOINTS /dev/disk/by-partlabel/recovery-data
sudo mkfs.ext4 -m 0 -L writable /dev/disk/by-partlabel/recovery-data
```

**What to expect:** the partition isn't mounted, and `mkfs.ext4` asks before it replaces the old filesystem. Then do step 8 again.

### Remove it and get the space back

Do this from a live USB, not from recovery. Press `e` on its boot menu and use `nopersistent`. Set the variables and `check_disk` from step 1, then run

```bash
check_disk && sudo sfdisk --wipe never "$DISK" < "$BACKUP/partitions.before"
sudo udevadm settle
sudo ntfsresize "$PART"
```

**What to expect:** the two recovery partitions are gone, and the partition you shrank is back to its old size. For ext4, use `sudo e2fsck -f "$PART"` and `sudo resize2fs "$PART"` instead of `ntfsresize`.

**If it goes wrong:** if you changed other partitions on the drive since the backup, don't restore the old table. Delete the two recovery partitions and grow the other one in GParted instead.

## References

- [sfdisk manual](https://man7.org/linux/man-pages/man8/sfdisk.8.html)
- [ntfsresize manual](https://manpages.ubuntu.com/manpages/noble/man8/ntfsresize.8.html)
- [casper manual](https://manpages.ubuntu.com/manpages/noble/man7/casper.7.html) - the boot options used in `grub.cfg`
- [efibootmgr](https://github.com/rhboot/efibootmgr)
