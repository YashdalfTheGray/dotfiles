# Server

The machine in the corner that's always on. It runs Ubuntu 26.04 LTS, and you mostly get to it over SSH.

## What is this?

This is the server's zsh, tmux, and Neovim config, plus the scripts that set it up. The files in your home folder link to the ones here, so edit them here. The server is called Agra, in case you're wondering about the name in the scripts.

## How do I set it up?

Clone this repo somewhere it can stay, since your home folder links to it. Then run these from the repo root, in this order:

1. Run `./server/scripts/install-packages.sh` to install the apt packages.
1. Run `sudo ./server/scripts/install-tools.sh` to install Go, Terraform, the AWS CLI, and the Session Manager plugin.
1. Run `./server/scripts/setup-home.sh` to set up zsh, tmux, Neovim, Node, uv, Rust, and rbenv. This one runs without `sudo`.
1. Run `chsh -s /usr/bin/zsh`, then log in again.
1. Set up Git signing and Docker using the sections below.

Neovim builds its syntax parsers in the background the first time you open it, so give it a minute before you quit.

Tailscale, remote desktop, the firewall, and the recovery drive were set up before any of this, so these scripts don't cover them. The Docker script expects Tailscale and the firewall to be there already.

### Git signing

`linux/scripts/setup-git-ssh.sh` expects the 1Password app, which the server doesn't have. Do this instead:

```bash
ssh-keygen -t ed25519 -N '' -f ~/.ssh/git_signing -C "$USER@$(hostname)"
git config --global user.name "Your Name"
git config --global user.email "your@email.com"
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/git_signing.pub
git config --global commit.gpgsign true
git config --global tag.gpgsign true
gh auth login --hostname github.com --git-protocol https --web
```

Then add `~/.ssh/git_signing.pub` to GitHub with **Key type: Signing Key**. The key has no passphrase because signing has to keep working after a reboot when nobody's around. That means anyone who gets hold of the file can sign as you, so remove it from GitHub if that ever happens.

### Docker

Docker changes firewall rules, and this machine routes traffic for Tailscale, so a bad install could lock you out. Because of that, Docker starts on a 10 minute trial.

1. Run `sudo ./server/scripts/install-docker.sh`.
1. Go through the checks it prints, from another device.
1. Run `sudo ./server/scripts/install-docker.sh confirm` to keep it. If you don't, it stops itself and won't start at boot.
1. Run `sudo usermod -aG docker "$USER"` and reboot if you want to use `docker` without `sudo`. This gives anything running as you root access without a password.

Published ports only listen on localhost. To reach a container from somewhere else, put the address in the port mapping, for example `-p 192.0.2.10:8080:80`.

## Resources

- [Linux runbooks](../linux/runbooks/README.md) - for when it won't boot or a drive looks suspicious
