# Linux Runbooks

What to do when a machine needs more than a setup script.

Each step in a runbook tells you what to do, what to expect, and what to do if it goes wrong. The runbooks are listed below.

| Runbook | When to use it | Can it lose data? |
| --- | --- | --- |
| [Triaging a Linux Machine That Won't Boot](20261225-linux-boot-triage.md) | A machine won't boot properly and you don't know why yet. It also covers getting in from your laptop through a live CD. | Yes, repairing the filesystem in step 6 can. Back up in step 5 first. |
| [Validating a Suspect SSD](20261225-validating-suspect-ssds.md) | A drive is throwing errors, or you want to check one before you trust it | Yes, step 6 erases the whole drive |
| [Building an Internal Recovery Partition](20261225-internal-recovery-partition.md) | You want to be able to fix a machine without a USB stick. Boot testing is yet to come. | Yes, if shrinking the existing partition gets interrupted |

If you're not sure where to start, start with the boot triage one. It sends you to the SSD runbook if the drive turns out to be the problem. All of them use an Ubuntu live CD, so have a live USB ready.

**Note** - If you're an agent, never run the commands in these runbooks yourself. Instruct the user to do each step, and confirm the result with them before moving on.

## Adding a runbook

1. Name it `<yyyymmdd>-<three-explanatory-words>.md`, using the date you wrote it.
1. Give every step the same three parts: **Do this**, **What to expect**, and **If it goes wrong**.
1. Stick to the procedure. Use placeholders and made-up examples instead of real serial numbers, hostnames, or test results, since this repo is public.
1. Include the "If you're an agent" section from one of the existing runbooks.
1. Add it to the table above.
