# Building an Internal Recovery Partition

Put a bootable Ubuntu live environment on a drive inside the machine, so that you can fix it without a USB stick.

**Use this when** you want to be able to repair a machine that you aren't always sitting in front of, or you want your USB stick back.

Run steps 1 through 6 from an Ubuntu live USB in Bash, at the keyboard or over SSH. You need the keyboard for the first boot in step 7. Run step 8 inside recovery and step 9 from the main OS.

**This shrinks an existing partition.** Its files should survive, but back them up first, since a power cut at the wrong time can lose them.

**Already built it?** Start at [step 8](#8-set-it-up-for-remote-access) to configure remote access, or [step 9](#9-boot-into-recovery-remotely) to boot it once from the main OS.

## How it works

You take 64 GiB off the end of an existing partition and split it in two.

| Partition | Size | Format | What it's for |
| --- | --- | --- | --- |
| `recovery-boot` | 16 GiB | FAT32 | A copy of the live CD and its UEFI bootloader |
| `recovery-data` | 48 GiB | ext4, labeled `writable` | Everything you change or install, so that it survives a reboot |

Casper is the part of the live CD that sets up the filesystem at boot. It looks for a partition labeled `writable`, or `casper-rw` if there isn't one, and saves your changes there.

If you already have a build with different partition names, use the actual paths from `lsblk` or `/dev/disk/by-partuuid/` wherever the examples use `by-partlabel`.

The examples use a machine named `spiderman`, a recovery environment named `spiderman-recovery`, an administrator named `peter`, the domain `home.internal`, a `192.168.1.0/24` network, and an Ethernet port named `eno1`. Substitute your own values throughout.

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
| The partition is ext4 | Use a separate ext4 backup and resize procedure. The commands below assume NTFS. |
| The partition is BitLocker, LVM, RAID, or ZFS | Pick another drive |

## 2. Back it up and plan the layout

**Do this**

Save the partition table and the filesystem. Use the same by-id path when comparing dumps later. `ntfsclone` only saves the space that's in use.

```bash
sudo mkdir -p "$BACKUP"
findmnt -T "$BACKUP"
```

Confirm the mount is the separate backup drive before continuing. Use a fresh directory for each build.

```bash
check_disk && sudo sfdisk --dump "$DISK" | sudo tee "$BACKUP/partitions.before"
sudo ntfsclone --save-image --output "$BACKUP/partition.ntfsclone" "$PART"
sudo ls -lh "$BACKUP"
```

Then work out where everything goes. This only does math, it doesn't change the drive.

```bash
BOOT_GIB=16
DATA_GIB=48
SECTOR=$(sudo sed -n 's/^sector-size: //p' "$BACKUP/partitions.before")
read -r START SIZE < <(sudo sed -nE "s/.*[^0-9]${NUM} : start= *([0-9]+), size= *([0-9]+),.*/\1 \2/p" "$BACKUP/partitions.before")
MIB=$((1048576 / SECTOR))
END=$(((START + SIZE) / MIB * MIB))
DATA_START=$((END - DATA_GIB * 1024 * MIB))
BOOT_START=$((DATA_START - BOOT_GIB * 1024 * MIB))
NEW_SIZE=$((BOOT_START - START))
FS_MIB=$((NEW_SIZE / MIB - 1))
LAST=$(sudo sed -nE 's/.* : start= *([0-9]+),.*/\1/p' "$BACKUP/partitions.before" | sort -n | tail -1)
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
PLAN=$(mktemp)
{
  sudo sed -E "s/(start= *${START}, size= *)${SIZE},/\1${NEW_SIZE},/" "$BACKUP/partitions.before"
  echo "start=${BOOT_START}, size=$((BOOT_GIB * 1024 * MIB)), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"recovery-boot\""
  echo "start=${DATA_START}, size=$((DATA_GIB * 1024 * MIB)), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name=\"recovery-data\""
} > "$PLAN"
check_disk && sudo sfdisk --no-act --wipe never --wipe-partitions never "$DISK" < "$PLAN"
```

Keep this shell open. If the `New situation` looks right, write it.

```bash
check_disk && sudo sfdisk --dump "$DISK" | sudo cmp - "$BACKUP/partitions.before" &&
  sudo sfdisk --lock=yes --wipe never --wipe-partitions never "$DISK" < "$PLAN"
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
| `cmp` says the files differ | The table changed since your backup. Stop and compare the current table with the original. Keep the pre-shrink backup intact. |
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
(
  set -euo pipefail
  check_disk
  for p in "$BOOT" "$DATA"; do
    [[ "$(lsblk -dn -o PKNAME "$p")" == "$(lsblk -dn -o KNAME "$DISK")" ]]
    [[ -z "$(lsblk -dn -o FSTYPE "$p")" ]]
  done
  [[ "$(sudo blockdev --getsize64 "$BOOT")" == "$((BOOT_GIB * 1024**3))" ]]
  [[ "$(sudo blockdev --getsize64 "$DATA")" == "$((DATA_GIB * 1024**3))" ]]
  sudo mkfs.fat -F 32 -n RECOVERY "$BOOT"
  sudo mkfs.ext4 -m 0 -L writable "$DATA"
  sudo udevadm settle
) && echo "Formatted"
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

You get `Formatted`. The second `rsync` prints no file names, which means everything matches. The last command lists `bootx64.efi`, `grubx64.efi`, `vmlinuz`, and `initrd`.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `lsblk` shows a filesystem on either partition, or the wrong drive | Stop. You're looking at a different partition with the same name. |
| You don't get `Formatted` | One of the checks failed, so don't go on. Make sure that `DISK`, `BOOT_GIB`, and `DATA_GIB` are still set in this shell, and that both partitions are empty and on the right drive. |
| `skipping non-regular file` | Ignore it. FAT32 can't store links, and you don't need them to boot. |
| `File too large` | FAT32 stops at 4 GiB per file. Use a live CD whose files in `/cdrom/casper` are all smaller than that. |
| The second `rsync` lists files | Run the copy again. If it keeps happening, check the health of both drives. |

## 6. Set up the boot menu

**Do this**

```bash
RECOVERY_HOST=spiderman-recovery   # a short name that's different from the main OS
BOOT_UUID=$(lsblk -dn -o UUID "$BOOT")
echo "$BOOT_UUID"
sudo cp -n /mnt/recovery/boot/grub/grub.cfg /mnt/recovery/boot/grub/grub.cfg.original
sudo tee /mnt/recovery/boot/grub/grub.cfg >/dev/null <<EOF
set default=0
set timeout=10
set timeout_style=menu

search --no-floppy --fs-uuid --set=root ${BOOT_UUID}
loadfont unicode

menuentry "Recovery" {
    set gfxpayload=keep
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} persistent hostname=${RECOVERY_HOST} quiet splash ---
    initrd /casper/initrd
}

menuentry "Recovery (clean session)" {
    set gfxpayload=keep
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} nopersistent quiet splash ---
    initrd /casper/initrd
}

menuentry "Recovery (safe graphics)" {
    linux /casper/vmlinuz boot=casper live-media=/dev/disk/by-uuid/${BOOT_UUID} persistent hostname=${RECOVERY_HOST} nomodeset ---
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

**Do this**

1. Shut down cleanly.

   ```bash
   sync
   sudo umount /mnt/recovery
   sudo systemctl poweroff
   ```

1. Unplug the live USB. This matters because the bootloader can pick the USB stick's menu over the internal one.
1. Turn the machine on and open its one-time boot menu, usually F8, F11, or F12.
1. Pick the `UEFI:` entry for the drive, and then `Recovery`.
1. Open a terminal and run

   ```bash
   test -d /sys/firmware/efi && echo "UEFI boot"
   findmnt -no SOURCE,UUID /cdrom
   cat /proc/cmdline
   hostname
   df -h /
   lsblk -o NAME,SIZE,PARTLABEL,LABEL,MOUNTPOINTS
   ```

**What to expect**

- `UEFI boot`, and the ID from step 6 next to `/cdrom`.
- `persistent hostname=spiderman-recovery` in the command line, and `spiderman-recovery` as the hostname.
- `/` is `/cow` with a bit less than 48 GiB. `lsblk` can show a blank mount point for `writable` even when your changes are being saved.

To check that changes are saved, run `echo recovery | sudo tee /etc/recovery-marker`. Do the first part of step 8 before you reboot, since the shutdown can hang without it. Then look for the file with `cat /etc/recovery-marker` on the next boot.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| There's no `UEFI:` entry for the drive | Turn off CSM or legacy boot in the BIOS and look again. If it's still missing, boot the live USB in UEFI mode and do step 9 from there, then pick `Recovery` from the boot menu. |
| Secure Boot blocks it | Run step 5's copy again. If it still won't boot, check the signature and provenance of the live image and its EFI files before changing firmware settings. |
| You get a `grub>` prompt | Run `search --file --set=root /casper/vmlinuz`, then `configfile /boot/grub/grub.cfg` |
| It can't find the live filesystem | Boot the live USB and check that the ID in `grub.cfg` matches `lsblk -o NAME,UUID,PARTLABEL` |
| It boots, but nothing is saved | Check that `recovery-data` is labeled `writable`. If not, boot the live USB and run `sudo e2label /dev/disk/by-partlabel/recovery-data writable`. |

## 8. Set it up for remote access

Run all of this in the normal `Recovery` session, since the clean one doesn't save anything. The last two parts are optional.

### Make shutdown unattended

**Do this**

Casper can wait for someone to remove the installation medium and press Enter. On an internal drive that can leave you without SSH for half an hour, until systemd gives up on waiting. Check that your version has a way to skip it.

```bash
grep -n 'casper-no-prompt' /sbin/casper-stop
```

If that prints something, have systemd create the file at every boot, and turn off sleep.

```bash
echo 'f /run/casper-no-prompt 0644 root root -' |
  sudo tee /etc/tmpfiles.d/recovery.conf
sudo systemd-tmpfiles --create /etc/tmpfiles.d/recovery.conf
ls -l /run/casper-no-prompt
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
```

**What to expect**

`/run/casper-no-prompt` exists, and `sudo reboot` restarts the machine without anyone pressing Enter.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `grep` prints nothing | Your version of Casper doesn't check for the file. Expect to press Enter at the machine on every reboot. |
| A desktop session blocks the reboot | Check `systemd-inhibit --list`, save your work, and use `sudo systemctl reboot -i`. The `-i` doesn't answer Casper's prompt, so you still need the file. |
| SSH is down for half an hour during a reboot | Run `sudo journalctl -b -1 -n 60 --no-pager` and look for `casper.service` followed by a reboot timeout. If it's there, check that the file exists. |

### Give recovery its own login

**Do this**

The live account's password can reset at boot, so create your own administrator. Use a password for `sudo`, and a separate SSH key for this environment. The private key stays on your client.

```bash
sudo apt update
sudo apt install openssh-server smartmontools gddrescue fio tmux ntfs-3g efibootmgr ethtool wget
sudo adduser peter
sudo usermod -aG sudo peter
sudo systemctl enable --now ssh
sudo sshd -t
ip -br addr
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

On your client, save the recovery **public** key to `~/.ssh/recovery.pub`, and copy it over using the machine's current address. The `-f` lets you do this when the private key only lives in an agent like 1Password. Before you accept the host key, compare it to the fingerprint that the last command printed.

```bash
ssh-copy-id -f -i ~/.ssh/recovery.pub -o HostKeyAlias=spiderman-recovery peter@192.168.1.10
```

Add this to `~/.ssh/config` on the client. The agent path is for 1Password on Linux, so use the one for your agent.

```sshconfig
Host spiderman-recovery
  HostName spiderman-recovery.home.internal
  User peter
  HostKeyAlias spiderman-recovery
  IdentityAgent ~/.1password/agent.sock
  IdentityFile ~/.ssh/recovery.pub
  IdentitiesOnly yes
  ForwardAgent no
```

Keep your first session open and try the key from another terminal. The address goes on the command line until the name works.

```bash
ssh -o HostName=192.168.1.10 -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no spiderman-recovery
```

Run `whoami` and `sudo whoami`. Then reboot into `Recovery` with step 9, or from the boot menu, log in again, and run

```bash
cat /etc/recovery-marker
ls -l /run/casper-no-prompt
sudo journalctl -b -1 -u casper.service --no-pager
```

**What to expect**

`peter` and `root`, both before and after the reboot. The marker and `casper-no-prompt` are still there. Don't change the network until this works.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `ssh-copy-id` can't log in with a password | At the machine, run `sudo install -d -m 700 -o peter -g peter /home/peter/.ssh`, paste the public key into `sudoedit /home/peter/.ssh/authorized_keys`, then set its owner to `peter:peter` and its mode to `600` |
| `Permission denied` | Check the username, key, and agent. `ssh -v spiderman-recovery` shows you which key the client offers. |
| `Connection refused` | At the machine, check `hostname -I`, `sudo sshd -t`, and `sudo journalctl -b -u ssh.service -u ssh.socket --no-pager`. Socket activation can start the service on demand, so `ssh.service` being inactive isn't always a problem. |
| `apt` fails on a kernel or `kdump` package | Don't run full upgrades in here, since a live CD can't upgrade its own kernel. Install only what you need, and rebuild from a newer live CD when you want a newer kernel. |
| A saved change breaks the boot | Pick the clean session at the machine. It skips your account, network, and SSH setup. See [Appendix A](#appendix-a-starting-over-or-removing-it). |

### Give the two systems separate addresses

This is optional. Skip it if you're fine with both systems sharing an address.

Both systems use the same Ethernet port, so your router can't tell them apart. The main OS keeps the hardware MAC, and recovery gets a made-up one. Pick one that starts with `02` and that nothing else on your network uses.

| System | DHCP reservation | DNS name |
| --- | --- | --- |
| Main OS | Hardware MAC → `192.168.1.10` | `spiderman.home.internal` |
| Recovery | `02:00:00:00:00:11` → `192.168.1.11` | `spiderman-recovery.home.internal` |

**Do this**

Add the recovery reservation and DNS name to your router. In UniFi Network, that's **Client Devices → Add Client**, with **Fixed IP Address** and **Local DNS Record** turned on. If you can't find it afterward, select **Offline** and move the time slider to **All**, since it hasn't connected yet.

Then check the connection in recovery.

```bash
nmcli connection show --active
sudo netplan get ethernets.eno1
cat /sys/class/net/eno1/address
```

The rest assumes NetworkManager, with `eno1` as both the interface and the Netplan ID, and a connection named `netplan-eno1`. Leave `50-cloud-init.yaml` and any `match.macaddress` alone, since that one has to stay the hardware MAC.

Put the change in `/run` first, so that a reboot throws it away.

```bash
sudo mkdir -p /run/netplan
sudo install -m 600 /dev/null /run/netplan/99-recovery.yaml
sudo tee /run/netplan/99-recovery.yaml >/dev/null <<'EOF'
network:
  version: 2
  ethernets:
    eno1:
      macaddress: "02:00:00:00:00:11"
      networkmanager:
        passthrough:
          ipv4.dhcp-client-id: "mac"
          ipv4.dhcp-hostname: "spiderman-recovery"
          ipv6.dhcp-hostname: "spiderman-recovery"
EOF
sudo netplan generate
sudo netplan get ethernets.eno1
sudo cat /run/NetworkManager/system-connections/netplan-eno1.nmconnection
```

Check that the last file has `cloned-mac-address=02:00:00:00:00:11`, `dhcp-client-id=mac`, and the recovery hostname before you go on.

Next, set up a rollback. **This reboots the machine in five minutes unless you cancel it**, so save your work first. Also check the boot order in step 9, since the rollback boots whatever is first.

```bash
sudo systemd-run --unit=recovery-network-rollback --on-active=5m /usr/bin/systemctl reboot -i
systemctl list-timers recovery-network-rollback.timer
```

Once the timer is counting down, switch over. Your SSH session will drop.

```bash
sudo systemd-run --unit=recovery-network-switch \
  /bin/bash -c 'netplan apply && nmcli connection up netplan-eno1'
```

Reconnect from your client with `ssh -o HostName=192.168.1.11 spiderman-recovery`, then cancel the rollback and check everything.

```bash
sudo systemctl stop recovery-network-rollback.timer
ip -br addr
cat /sys/class/net/eno1/address
ip -4 route
getent hosts spiderman-recovery.home.internal
```

If the MAC, address, gateway, and DNS name are all right, make it permanent.

```bash
(
  set -eu
  file=99-recovery.yaml
  sudo install -m 600 "/run/netplan/$file" "/etc/netplan/$file"
  sudo cmp "/run/netplan/$file" "/etc/netplan/$file"
  sudo rm "/run/netplan/$file"
  sudo netplan generate
  sync
) && echo "Saved"
```

**What to expect**

You get `Saved`. After a reboot into `Recovery`, `ssh spiderman-recovery` works without the address, and `ip -br addr` shows `192.168.1.11`. `hostname -f` can still print the short name, since Casper writes that to `/etc/hosts` at boot.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| You can't reconnect after the switch | Wait for the rollback to reboot the machine, then use the old address |
| The generated file is missing the new MAC | Don't switch. Check that the Netplan ID in your file matches the one from `sudo netplan get`. |
| It gets a different address than you reserved | Check the MAC in the reservation, and that nothing else has that address |
| The name doesn't resolve | Check the DNS record on your router, and that your client uses the router for DNS |

### Use recovery as a Tailscale subnet router and exit node

This is optional. Recovery gets its own Tailscale identity, so don't copy the main OS's Tailscale state over.

**Do this**

Install it. These package sources are for Ubuntu 26.04. For another release, use the [matching repository](https://pkgs.tailscale.com/stable/).

```bash
(
  set -eu
  . /etc/os-release
  test "$VERSION_CODENAME" = resolute
  tmp=$(mktemp -d)
  base=https://pkgs.tailscale.com/stable/ubuntu/resolute
  wget -O "$tmp/key" "$base.noarmor.gpg"
  wget -O "$tmp/list" "$base.tailscale-keyring.list"
  sudo install -Dm644 "$tmp/key" /usr/share/keyrings/tailscale-archive-keyring.gpg
  sudo install -m644 "$tmp/list" /etc/apt/sources.list.d/tailscale.list
  sudo apt-get update
  sudo apt-get install tailscale
  sudo systemctl enable --now tailscaled
) && echo "Installed"
```

Turn on forwarding.

```bash
sudo tee /etc/sysctl.d/99-tailscale.conf >/dev/null <<'EOF'
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
EOF
sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
```

Speed up UDP forwarding, now and every time the connection comes up. Check `command -v ethtool` and change the path if yours is different.

```bash
sudo tee /etc/NetworkManager/dispatcher.d/90-tailscale-gro >/dev/null <<'EOF'
#!/bin/sh
if [ "$1" = "eno1" ] && [ "$2" = "up" ]; then
  /usr/sbin/ethtool -K eno1 rx-udp-gro-forwarding on rx-gro-list off
fi
EOF
sudo chown root:root /etc/NetworkManager/dispatcher.d/90-tailscale-gro
sudo chmod 755 /etc/NetworkManager/dispatcher.d/90-tailscale-gro
sudo /etc/NetworkManager/dispatcher.d/90-tailscale-gro eno1 up
```

Then connect. Only advertise the network that you mean to expose, and leave out `--advertise-exit-node` if you only need the subnet. This keeps using your router for DNS and regular OpenSSH for logins.

```bash
sudo tailscale up \
  --hostname=spiderman-recovery \
  --advertise-routes=192.168.1.0/24 \
  --advertise-exit-node \
  --accept-routes=false \
  --accept-dns=false
```

Open the login link on your client. Then, in the Tailscale admin console, open **Machines** and select the recovery machine.

1. Add a tag if your policy uses them, for example `tag:home`, and check that the policy allows the access you want.
1. Under **Edit route settings**, approve the subnet and **Use as exit node**.
1. Check the key expiry, since adding a tag after login can leave the old expiry date in place. Either plan to renew it, or choose **Disable Key Expiry** and remove the machine when you retire it.

Reboot into `Recovery`, and check it.

```bash
systemctl is-enabled tailscaled
systemctl is-active ssh tailscaled
sysctl net.ipv4.ip_forward net.ipv6.conf.all.forwarding
ip -6 route show default dev eno1
tailscale status --self --peers=false
tailscale ip -4
sudo ethtool -k eno1 | grep -E 'rx-udp-gro-forwarding|rx-gro-list'
```

**What to expect**

- `tailscaled` is enabled, both services are active, and both forwarding values are `1`.
- There's a default IPv6 route on `eno1` if your network has IPv6.
- Recovery has its own Tailscale address and offers an exit node.
- `rx-udp-gro-forwarding: on` and `rx-gro-list: off`.
- `ssh -o HostName=<tailscale-ip> spiderman-recovery` works from another Tailscale machine.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| You don't get `Installed` | Check `VERSION_CODENAME` in `/etc/os-release`. If it isn't `resolute`, use the repository for your release. |
| It warns that other machines advertise routes, but accepting routes is off | Ignore it. Recovery shares its own network and doesn't need theirs. |
| `accept_ra` is 0 | Ignore it if you have a default IPv6 route, since NetworkManager handles router advertisements itself. Don't force it to 2. |
| Other machines can't reach the subnet | Check that the route is approved in the admin console, and that the policy allows it |

## 9. Boot into recovery remotely

**Do this**

From the main OS, find the recovery EFI partition and its firmware entry. Compare the partition's **PARTUUID** with the GUID in `HD(...,GPT,...)`. The FAT32 filesystem UUID used in GRUB is a different identifier.

```bash
lsblk -o NAME,PARTLABEL,LABEL,UUID,PARTUUID
sudo efibootmgr -v
```

An existing `UEFI OS` entry pointing to that partition and `\EFI\BOOT\BOOTX64.EFI` works. During a recovery boot, `BootCurrent` identifies the entry that worked. Record its number. If the entry already exists, skip creation.

If it's missing, set `BOOT` to the recovery EFI partition from step 5. Run this from Linux booted in UEFI mode.

```bash
BOOT=/dev/disk/by-partlabel/recovery-boot
sudo efibootmgr --create-only \
  --disk "/dev/$(lsblk -dn -o PKNAME "$BOOT")" \
  --part "$(cat "/sys/class/block/$(basename "$(readlink -f "$BOOT")")/partition")" \
  --label "Recovery" \
  --loader '\EFI\BOOT\BOOTX64.EFI'
sudo efibootmgr -v
```

For repeated recovery boots while the main disk is out, put recovery first in the firmware boot order. Once the main OS is installed, put its entry first and recovery second. Preserve the other entries. `sudo efibootmgr -o 0003,0002` is an example only for a machine with those exact entries.

For a **single** recovery boot, use the four hex digits from the matching entry. Verify `BootNext` before rebooting.

```bash
sudo efibootmgr --bootnext 0003   # replace 0003 with your recovery entry
sudo efibootmgr
```

If it's wrong, cancel with `sudo efibootmgr -N`. Otherwise run `sudo reboot` and reconnect with `ssh spiderman-recovery`.

**What to expect**

Recovery starts once. The next reboot follows the normal boot order. Firmware fallback can handle a missing bootloader, but a hang after the main OS starts can still require console access.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| EFI variables are unavailable | Boot Linux in UEFI mode. |
| The main OS starts anyway | Check the partition GUID and loader path. Use the firmware's one-time boot menu if it ignores the entry. |

## Things to know once it's there

- **Your live USB will use the internal partition's saved changes** when you boot it on this machine, because `writable` wins over `casper-rw`. To avoid that, press `e` on its boot menu and replace `persistent` with `nopersistent`.
- **Don't pick this drive when you install an OS**, unless you choose the partitions by hand. "Erase disk" would erase recovery too.
- **It dies with the drive it's on.** Keep a live USB around.

## Appendix A: Starting over or removing it

### Reset your changes

Do this from the clean session. Confirm `nopersistent` in `/proc/cmdline` and verify the partition identity before formatting. Retire the old Tailscale identity and record the new SSH host fingerprint after rebuilding. It erases everything you installed or saved in recovery and leaves the live CD alone.

```bash
lsblk -o NAME,SIZE,LABEL,PARTLABEL,MOUNTPOINTS /dev/disk/by-partlabel/recovery-data
sudo mkfs.ext4 -m 0 -L writable /dev/disk/by-partlabel/recovery-data
```

**What to expect:** the partition isn't mounted, and `mkfs.ext4` asks before it replaces the old filesystem. Then do step 8 again.

### Remove it and get the space back

Do this from a live USB, not from recovery. Press `e` on its boot menu and use `nopersistent`. Set the variables and `check_disk` from step 1. Compare `sudo sfdisk --dump "$DISK"` with `sudo cat "$BACKUP/partitions.before"` first. Only proceed if the disk ID, original partition IDs and starts match and the only changes are the shrink and two additions. For the NTFS layout run

```bash
(
  set -euo pipefail
  check_disk
  sudo sfdisk --wipe never --wipe-partitions never "$DISK" < "$BACKUP/partitions.before"
  sudo udevadm settle
  sudo sfdisk --verify "$DISK"
  sudo ntfsresize "$PART"
)
```

**What to expect:** the two recovery partitions are gone, and the partition you shrank is back to its old size.

**If it goes wrong:** if you changed other partitions on the drive since the backup, don't restore the old table. Delete the two recovery partitions and grow the other one in GParted instead.

## References

- [NetworkManager and IPv6 router advertisements](https://bugzilla.gnome.org/show_bug.cgi?id=747814)
- [sfdisk manual](https://man7.org/linux/man-pages/man8/sfdisk.8.html)
- [ntfsresize manual](https://manpages.ubuntu.com/manpages/noble/man8/ntfsresize.8.html)
- [casper manual](https://manpages.ubuntu.com/manpages/noble/man7/casper.7.html) - the boot options used in `grub.cfg`
- [efibootmgr](https://github.com/rhboot/efibootmgr)
- [Netplan YAML reference](https://netplan.readthedocs.io/en/stable/netplan-yaml/)
- [NetworkManager dispatcher](https://www.networkmanager.dev/docs/api/latest/NetworkManager-dispatcher.html)
- [Tailscale subnet routers](https://tailscale.com/docs/features/subnet-routers)
- [Exit nodes](https://tailscale.com/docs/features/exit-nodes/how-to/setup)
- [Tailscale key expiry](https://tailscale.com/docs/features/access-control/key-expiry)
- [UDP forwarding performance](https://tailscale.com/docs/reference/best-practices/performance)
