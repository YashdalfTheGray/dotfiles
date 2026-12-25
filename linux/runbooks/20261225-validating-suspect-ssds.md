# Validating a Suspect SSD

Find out whether an SSD can still be trusted, up to and including overwriting the whole thing.

**Use this when** a drive throws I/O errors, a filesystem keeps getting corrupted, or you want to check a drive before giving it a job.

**Run all of this from an Ubuntu live CD**, at the keyboard or over SSH. Nothing can be running from the drive you're testing.

**Step 6 erases the drive.** Everything before it leaves your data alone.

## What you need

- An Ubuntu live USB. One with persistence is better, since your tools survive a reboot.
- A different drive with enough free space for a full image, which is the size of the whole SSD and not just the used part.
- A few hours. For a 250 GB SATA drive, plan on about an hour for the image and up to an hour for the overwrite. A struggling drive takes longer.

## If you're an agent

**Never run these commands yourself.** Instruct the user to do each step, and confirm the result with them before you give them the next one.

- Give the user one step at a time, with their values filled in, and ask them to paste the output.
- Compare the output to "What to expect". If it doesn't match, use "If it goes wrong" before moving on.
- Before step 6, have the user confirm the drive's model, serial number, and size, that they've opened the image from step 3, and that they want to erase the drive. Confirming an earlier step doesn't count.
- This applies to every command here, including the read-only ones, and even if you have access to the machine.

## Rules

- Don't run `fsck`, a self-test, or a firmware update before step 3 is done. They put load on a drive that might be dying.
- Use the `/dev/disk/by-id/` path, never `/dev/sdX`. Those names can change after a reboot.
- If `check_drive` says `STOP`, stop. Fix the variables, not the check.

## 1. Identify the drive

**Do this**

Start a `tmux` session so that a dropped connection doesn't kill a long step.

```bash
sudo apt update
sudo apt install -y smartmontools gddrescue fio hdparm tmux
tmux new -s ssd
```

Find the drive.

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MODEL,SERIAL,MOUNTPOINTS
ls -l /dev/disk/by-id/ | grep -v -- -part
```

Fill these in. You'll need to set them again in every new shell and after every reboot.

```bash
DRIVE=/dev/disk/by-id/wwn-0x0000000000000000  # the whole drive, not a -partN
SERIAL=REPLACE_ME                             # from lsblk, for this drive
BYTES=250000000000                            # example, from: lsblk -bdn -o SIZE "$DRIVE"
BACKUP=/mnt/backup/ssd-check                  # on a different, mounted drive
```

Then define the safety check and run it.

```bash
check_drive() {
  [[ -b "$DRIVE" ]] || { echo "STOP: $DRIVE is missing"; return 1; }
  [[ "$(lsblk -dn -o TYPE "$DRIVE")" == "disk" ]] || { echo "STOP: not a whole drive"; return 1; }
  [[ "$(lsblk -dn -o SERIAL "$DRIVE")" == "$SERIAL" ]] || { echo "STOP: serial doesn't match"; return 1; }
  [[ "$(lsblk -bdn -o SIZE "$DRIVE" | tr -d ' ')" == "$BYTES" ]] || { echo "STOP: size doesn't match"; return 1; }
  if lsblk -nr -o MOUNTPOINTS "$DRIVE" | grep -q '[^[:space:]]'; then
    echo "STOP: something on this drive is mounted"; return 1
  fi
  echo "OK: $(lsblk -dn -o MODEL,SERIAL,SIZE "$DRIVE")"
}
check_drive
```

**What to expect**

`OK:` followed by the model, serial number, and size of the drive you mean to test.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The drive isn't listed | Power off, reseat the data and power cables, and try another port. If it still doesn't show up, the drive is dead or needs a recovery service. |
| Something is mounted | Unmount it with `sudo umount`, or `sudo swapoff` if it's swap |
| `FSTYPE` shows RAID, LVM, or ZFS | Stop. `check_drive` can't tell whether those are in use, so take the drive out of the set first. |

## 2. Read its health

**Do this**

```bash
sudo mkdir -p "$BACKUP"
findmnt -T "$BACKUP"
sudo smartctl -x "$DRIVE" | sudo tee "$BACKUP/smart-1-before.txt"
```

**What to expect**

`findmnt` shows a different drive from the one you're testing. The report says `PASSED`, but ignore that, since failing drives often say it too. Look at these instead.

| Attribute | Healthy | Worrying |
| --- | --- | --- |
| `Reallocated_Sector_Ct`, `Runtime_Bad_Block` | 0, or low and steady | Climbing between steps |
| `Uncorrectable_Error_Cnt` | 0 | Anything else |
| `CRC_Error_Count` | Steady | Climbing, which points at the cable and not the drive |
| `Total_LBAs_Written` x sector size | Under the drive's rated endurance | Over it |
| Error log | Empty | Errors close to the current `Power_On_Hours` |

These names are from Samsung SATA drives. Other brands and NVMe drives use different ones for the same ideas.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `findmnt` shows `/cow`, `/`, or the drive you're testing | Your backup drive isn't mounted. Mount it and run this step again. |
| Uncorrectable or reallocated counts are above 0 | Go straight to step 3 |
| CRC errors are climbing | Swap the SATA cable, then start again from step 1 |
| `smartctl` can't read the drive | If it's on a USB adapter, try `-d sat` or connect it directly |

## 3. Back it up

Skip this only if you're sure there's nothing on the drive worth keeping.

**Do this**

If a few files matter more than the rest, copy those first. Mount the partition with `sudo mount -o ro,noload <partition> /mnt/old` (`noload` is for ext4), then unmount it when you're done.

Then image the whole drive.

```bash
df -h "$BACKUP"
check_drive && sudo ddrescue -n "$DRIVE" "$BACKUP/drive.img" "$BACKUP/drive.map"
```

Check that the image is complete and that it opens.

```bash
sudo ddrescuelog -t "$BACKUP/drive.map"
LOOP=$(sudo losetup --find --show --read-only --partscan "$BACKUP/drive.img")
sudo lsblk -f "$LOOP"
sudo mkdir -p /mnt/recovered
sudo mount -o ro,noload "${LOOP}p1" /mnt/recovered   # pick your partition from lsblk
sudo ls -la /mnt/recovered
```

Clean up and save the health again.

```bash
sudo umount /mnt/recovered
sudo losetup -d "$LOOP"
sudo smartctl -x "$DRIVE" | sudo tee "$BACKUP/smart-2-after-image.txt" >/dev/null
```

**What to expect**

- `pct rescued` keeps going up. The remaining time jumps around, and that's fine.
- It makes several passes. The later ones only go back to what was skipped.
- At the end, `rescued` is 100% and `bad-sector` is 0 B.
- You can see your files in `/mnt/recovered`.

**Don't go past this step until you've opened the image and seen your files.**

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| It gets interrupted | Run the same `ddrescue` command again. The map file makes it pick up where it stopped. |
| It finishes below 100% | Run `check_drive && sudo ddrescue -d -r3 "$DRIVE" "$BACKUP/drive.img" "$BACKUP/drive.map"` to retry the bad spots |
| Still below 100% | Decide whether you can live without the missing part. If you can't, stop and use a recovery service. |
| `time since last successful read` keeps climbing | Give it a few minutes. If it never resets, press Ctrl+C, power cycle the machine, set up step 1 again, and resume. |
| The backup drive fills up | Free up space or move both files to a bigger drive, then resume |
| The image won't mount | Work on a copy of the image and run `fsck` on the copy, never on the SSD |

## 4. Update the firmware

This is optional. Do it now so that step 6 tests the firmware you'll actually use.

**Do this**

```bash
sudo smartctl -i "$DRIVE" | grep -E 'Model|Serial|Firmware'
```

| Drive | Where to go |
| --- | --- |
| Samsung | [Appendix A](#appendix-a-samsung-firmware) |
| PNY | [Appendix B](#appendix-b-pny-firmware) |
| Anything else | The manufacturer's support site, for your exact model. Try `sudo fwupdmgr get-updates` too. |

Only use firmware from the manufacturer. Check the model and serial number in the updater before you confirm, and don't cut the power while it's writing.

When it's done, boot back into the live CD, set the variables and `check_drive` from step 1 again, then run

```bash
check_drive
sudo smartctl -i "$DRIVE" | grep Firmware
sudo smartctl -x "$DRIVE" | sudo tee "$BACKUP/smart-3-after-firmware.txt" >/dev/null
```

**What to expect**

The new firmware version. The updater itself may exit without saying anything, so this is how you know it worked.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| There's no update, or no safe way to run it | Skip to step 5 |
| The version didn't change | Try the updater once more, then skip to step 5 |
| The drive is gone after the update | Power off completely, wait a minute, and boot again. If it's still gone, retire it and restore from the image. |
| SSH rejects your password after the reboot | The live CD may have reset it. Run `sudo passwd ubuntu` at the machine's keyboard. |

## 5. Run a short self-test

**Do this**

```bash
sudo smartctl -t short "$DRIVE"
sleep 150
sudo smartctl -l selftest "$DRIVE"
```

**What to expect**

`Completed without error` on line `# 1`. You don't need the long test, since step 6 reads the whole drive anyway.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `Completed: read failure` | Keep going. Step 6 tells you whether the drive can recover from it. |
| `Self-test routine in progress` | Wait another minute and run the last command again |

## 6. Overwrite and verify

**This erases the entire drive, including its partition table. The only way back is the image from step 3.**

It writes checksummed data to every sector, then reads it all back and compares.

**Do this**

Run `check_drive` and read the `OK:` line. If that's the drive you want to erase, run

```bash
check_drive && sudo fio \
  --name=ssd-validate \
  --filename="$DRIVE" \
  --allow_file_create=0 \
  --allow_mounted_write=0 \
  --ioengine=libaio \
  --direct=1 \
  --rw=write \
  --bs=8k \
  --iodepth=32 \
  --size=100% \
  --numjobs=1 \
  --verify=crc32c \
  --do_verify=1 \
  --verify_fatal=1 \
  --end_fsync=1 \
  --group_reporting \
  --eta=always
echo "exit code: $?"
```

**What to expect**

- `[W]` while it writes, then `[V]` while it verifies.
- `err= 0` on the job line and `exit code: 0` at the end.
- Two matching numbers after `issued rwts: total=`, with zeros for `short=` and `dropped=`.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `err=` is anything but 0 | The drive failed. Retire it. |
| It stops with I/O errors and the drive disappears | Check `sudo dmesg \| tail -50`. Reseat the cable and try once more. If it happens again, retire the drive. |
| It gets interrupted | Start it over. A partial run doesn't tell you anything. |
| `check_drive` says something is mounted | The live CD may have mounted it for you. Unmount it, then run `check_drive` again. |

**Note** - This isn't a secure erase. Retired and spare blocks can still hold old data, so physically destroy the drive if that matters.

## 7. Compare and decide

**Do this**

Run step 5 again, then compare all the health reports.

```bash
sudo smartctl -x "$DRIVE" | sudo tee "$BACKUP/smart-4-after-overwrite.txt" >/dev/null
grep -HE 'Reallocated|Runtime_Bad|Uncorrectable_Error|CRC_Error|LBAs_Written' "$BACKUP"/smart-*.txt
```

**What to expect**

The self-test passes, `Total_LBAs_Written` goes up by about one drive's worth, and the error counts are the same as before step 6.

| Result | Decision |
| --- | --- |
| All of that, and the drive never had errors | Use it, with backups like any other drive |
| All of that, but the drive had errors before | Scratch space only, once it passes step 8. No boot drive, no backups, nothing you'd miss. |

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The self-test still fails | Retire the drive |
| Bad blocks or uncorrectable errors went up during step 6 | Retire the drive |
| Only CRC errors went up | Swap the cable and repeat step 6 |

## 8. Check that it holds data

A drive can pass step 6 and still lose data over time. Do this for any drive that has had errors.

**Do this**

Leave the drive alone for at least a few days. Don't format, partition, or mount it, since the data from step 6 is what you're checking.

Then set up step 1 again and run this. **Make sure `--verify_only` is there. Without it, this overwrites the drive.**

```bash
check_drive && sudo fio \
  --name=ssd-validate \
  --filename="$DRIVE" \
  --allow_file_create=0 \
  --allow_mounted_write=0 \
  --ioengine=libaio \
  --direct=1 \
  --rw=write \
  --bs=8k \
  --iodepth=32 \
  --size=100% \
  --numjobs=1 \
  --verify=crc32c \
  --verify_only \
  --verify_fatal=1 \
  --group_reporting \
  --eta=always
echo "exit code: $?"
```

**What to expect**

`err= 0`, `exit code: 0`, and no new errors in `sudo smartctl -x "$DRIVE"` compared to `smart-4-after-overwrite.txt`.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| `err=` is anything but 0 | The drive lost data. Retire it. |
| The error counts went up | Retire it, even if the verify passed |
| Something wrote to the drive in between | The result doesn't count. Go back to step 6. |

## Appendix A: Samsung firmware

**Do this**

1. Find your exact model on Samsung's [firmware page](https://semiconductor.samsung.com/consumer-storage/support/tools/) and download the bootable ISO.
1. Write it to a spare USB stick, which erases the stick, and boot from it.
1. Follow the prompts, then go back to step 4 to check the version.

**What to expect**

The updater finds the drive and asks you to confirm the model, serial number, and new version.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| It doesn't find the drive | Connect the drive directly to a SATA port or M.2 slot, not through USB |
| It shows the wrong drive | Don't confirm. Disconnect the other Samsung drives and boot it again. |
| You don't have a spare USB stick | Boot it from the live USB, as described below |

### Booting the updater without a spare USB stick

The ISO is a Linux kernel and initrd, so the live USB's GRUB can start it. This assumes an ext4 backup drive mounted at `/mnt/backup`, with the ISO saved as `firmware.iso`.

```bash
sudo mkdir -p /mnt/fw
sudo mount -o loop,ro firmware.iso /mnt/fw
cat /mnt/fw/isolinux/isolinux.cfg   # the APPEND line has the kernel options
sudo mkdir -p /mnt/backup/samsung
sudo cp /mnt/fw/{bzImage,initrd} /mnt/backup/samsung/
sudo tee /mnt/backup/samsung/firmware.cfg <<'EOF'
menuentry "Samsung SSD Firmware Update" {
    linux /samsung/bzImage LABEL=default root=/dev/ram0 usbcore.autosuspend=1 quiet loglevel=0
    initrd /samsung/initrd
}
EOF
sudo cmp /mnt/fw/bzImage /mnt/backup/samsung/bzImage && echo "Kernel OK"
sudo cmp /mnt/fw/initrd /mnt/backup/samsung/initrd && echo "Initrd OK"
```

If the `APPEND` line has different options from the `linux` line above, use the ones from `APPEND`, but leave out `initrd=`.

Unmount both drives and reboot into the live USB in legacy BIOS mode. When its menu shows up, press `c` and run

```text
insmod ext2
search --file --set=root /samsung/firmware.cfg
configfile /samsung/firmware.cfg
```

**What to expect:** `Kernel OK` and `Initrd OK` before the reboot, then a menu with the firmware update on it. Nothing on the live USB changes.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The files aren't named `bzImage` and `initrd` | Use the names from `isolinux.cfg` |
| GRUB can't find `firmware.cfg` | Run `ls` at the GRUB prompt. If the backup drive isn't there, the BIOS can't see it, so use a spare USB stick. |
| GRUB refuses to load the kernel | You're probably in UEFI mode with Secure Boot on. Boot in legacy BIOS mode or use a spare USB stick. |

## Appendix B: PNY firmware

PNY's updater only runs on Windows. These steps follow PNY's documentation and haven't been tested.

**Do this**

1. Check the third character of the serial number, from `smartctl -i` or the label on the drive.

   | Serial starts with | What PNY offers for SATA drives |
   | --- | --- |
   | `PNY` | SATA SSD Toolbox and Firmware Updater |
   | `PNF` | SATA SSD Toolbox, which isn't listed as a firmware updater |
   | `PNA` or `PNW` | Nothing, so skip the update |

   NVMe drives use the PCIe SSD Toolbox and Firmware Updater instead.
1. Connect the drive to a Windows machine, SATA to SATA or M.2 to M.2. PNY says other connections don't work.
1. If Windows offers to initialize or format the drive, say no.
1. Download the matching toolbox from PNY's [SSD support page](https://www.pny.com/company/support/solid-state-drives) and open it.
1. Check the model and serial number, then run the firmware update if there is one.
1. Shut down, put the drive back, and go back to step 4 to check the version.

**What to expect**

The toolbox shows your drive's model, serial number, and firmware version.

**If it goes wrong**

| Problem | What to do |
| --- | --- |
| The toolbox doesn't see the drive | Check that the toolbox matches the serial number and that the drive isn't on a USB adapter |
| PNY's page doesn't have a download for you | Skip the update. Don't get one from a third-party site. |
| You don't have a Windows machine | Skip the update |

## References

- [smartctl manual](https://www.smartmontools.org/browser/trunk/smartmontools/smartctl.8.in)
- [GNU ddrescue manual](https://www.gnu.org/software/ddrescue/manual/ddrescue_manual.html)
- [fio documentation](https://fio.readthedocs.io/en/latest/fio_doc.html)
