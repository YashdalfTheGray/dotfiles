#!/usr/bin/env bash
# Installs Docker Engine on Agra without cutting off remote access.
#
#   sudo ./install-docker.sh            install, then start Docker on trial
#   sudo ./install-docker.sh confirm    keep it, and start it at boot
#   sudo ./install-docker.sh rollback   end the trial early
#
# During the trial, Docker stops itself after 10 minutes unless you confirm. It
# isn't enabled at boot until then, so a reboot also ends the trial.
# Doesn't add anyone to the docker group.
set -euo pipefail

TIMER=agra-docker-rollback
TRIAL_MARKER=/run/agra-docker-trial
SCRIPT_COPY=/run/agra-install-docker.sh
LOCK=/run/lock/agra-install-docker.lock
LOG_DIR=/var/log/agra-docker-install

if (( EUID != 0 )); then
  echo "Run this with sudo." >&2
  exit 1
fi

# Prints the network state that Docker must not change. Fails if a rule that
# Tailscale or RDP depends on is missing.
required_state() {
  local cmd rules masquerade
  for cmd in iptables ip6tables; do
    rules="$("$cmd" -w 5 -S FORWARD)" || return 1
    printf '%s %s\n' "$cmd" "${rules%%$'\n'*}"
    "$cmd" -w 5 -C FORWARD -j ts-forward || { echo "$cmd: no jump to ts-forward" >&2; return 1; }
    "$cmd" -w 5 -t nat -C POSTROUTING -j ts-postrouting || { echo "$cmd: no jump to ts-postrouting" >&2; return 1; }
    "$cmd" -w 5 -S ts-forward || return 1
    masquerade="$("$cmd" -w 5 -t nat -S ts-postrouting)" || return 1
    [[ "$masquerade" == *MASQUERADE* ]] || { echo "$cmd: Tailscale isn't masquerading" >&2; return 1; }
    printf '%s\n' "$masquerade"
  done
  sysctl net.ipv4.ip_forward net.ipv6.conf.all.forwarding || return 1
  nft -s list table inet agra_rdp || return 1
  tailscale ip || return 1
}

network_unchanged() {
  required_state > "$LOG_DIR/required.after" || return 1
  diff -u "$LOG_DIR/required.before" "$LOG_DIR/required.after"
}

record_network() {
  nft -s list ruleset > "$LOG_DIR/$1.nft"
  { ip -4 rule; ip -6 rule; ip -4 route show table all; ip -6 route show table all; } > "$LOG_DIR/$1.routes"
}

# The timeout matters because Docker's unit has no start timeout, and a hang here
# would hold the lock that the rollback timer needs.
docker_healthy() {
  timeout --kill-after=5s 15s docker info > /dev/null
}

# Stops Docker and undoes the changes that could block forwarding. Docker's own
# empty chains can stay behind until the next reboot. If a step fails, the trial
# marker stays so that you can run the rollback again.
rollback() {
  local failed=0
  timeout --kill-after=5s 60s systemctl disable --now docker.socket docker.service || failed=1
  iptables -w 5 -P FORWARD ACCEPT || failed=1
  ip6tables -w 5 -P FORWARD ACCEPT || failed=1
  if ip link show docker0 > /dev/null 2>&1; then
    ip link delete docker0 || failed=1
  fi
  if (( failed != 0 )); then
    echo "Part of the rollback failed. Fix the errors above, then run: sudo $0 rollback" >&2
    return 1
  fi
  rm -f "$TRIAL_MARKER"
  systemctl stop "$TIMER.timer" 2> /dev/null || true
}

# Only one of install, confirm, and rollback runs at a time. Whichever gets the
# lock second sees that the marker is gone.
exec 9> "$LOCK"
flock 9

case "${1:-install}" in
  install) ;;
  rollback)
    [[ -e "$TRIAL_MARKER" ]] || { echo "No Docker trial is running."; exit 0; }
    rollback
    echo "Docker is stopped and won't start at boot."
    exit 0
    ;;
  confirm)
    [[ -e "$TRIAL_MARKER" ]] || { echo "No Docker trial is running, so there's nothing to confirm." >&2; exit 1; }
    systemctl is-active --quiet "$TIMER.timer" || { echo "The trial's time is up. Run: sudo $0 rollback" >&2; exit 1; }
    if docker_healthy && network_unchanged && systemctl enable docker.service docker.socket; then
      rm -f "$TRIAL_MARKER"
      systemctl stop "$TIMER.timer" || true
      echo "Docker is confirmed and starts at boot."
      exit 0
    fi
    echo "Docker or the network isn't healthy. Rolling back." >&2
    rollback || true
    exit 1
    ;;
  *)
    echo "Usage: $0 [confirm|rollback]" >&2
    exit 2
    ;;
esac

if [[ -e "$TRIAL_MARKER" ]]; then
  echo "A Docker trial is already running. Confirm it or roll it back." >&2
  exit 1
fi
if systemctl is-active --quiet docker.service; then
  echo "Docker is already running. Nothing to do."
  exit 0
fi

echo "==> Checking the network before changing anything..."
mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"
required_state > "$LOG_DIR/required.before" || { echo "Nothing was changed." >&2; exit 1; }
if [[ "$(grep -c -- '-P FORWARD ACCEPT' "$LOG_DIR/required.before")" != 2 ]]; then
  echo "The FORWARD policy isn't ACCEPT for both IPv4 and IPv6. Nothing was changed." >&2
  exit 1
fi
record_network before

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

echo "==> Writing Docker daemon settings..."
#  - ip, default-network-opts: published ports listen on localhost unless a
#    port mapping names another address. Docker's rules bypass UFW, so this is
#    what keeps containers off the LAN by default.
#  - ip-forward-no-drop: stops Docker from changing the FORWARD policy to DROP,
#    since this machine routes a subnet and an exit node for Tailscale.
#  - default-address-pools: Docker's defaults include 192.168.0.0/16, which
#    overlaps the home networks this machine routes to.
cat > "$TMP_DIR/daemon.json" <<'JSON'
{
  "ip": "127.0.0.1",
  "default-network-opts": {
    "bridge": {
      "com.docker.network.bridge.host_binding_ipv4": "127.0.0.1"
    }
  },
  "ip-forward-no-drop": true,
  "default-address-pools": [
    { "base": "172.20.0.0/16", "size": 24 }
  ],
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
JSON
if [[ -f /etc/docker/daemon.json ]] && ! cmp -s "$TMP_DIR/daemon.json" /etc/docker/daemon.json; then
  echo "/etc/docker/daemon.json exists and is different. Merge it by hand first." >&2
  exit 1
fi
install -D -m 0644 "$TMP_DIR/daemon.json" /etc/docker/daemon.json

echo "==> Installing Docker Engine from Docker's apt repo ($CODENAME)..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o "$TMP_DIR/docker.gpg"
install -D -m 0644 "$TMP_DIR/docker.gpg" /etc/apt/keyrings/docker.gpg
cat > /etc/apt/sources.list.d/docker.sources <<REPO
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.gpg
REPO
apt-get update

# The packages enable and start Docker on install. A mask stops that, and if
# this script is interrupted, Docker stays masked until you run it again.
systemctl mask docker.service docker.socket
apt-get install -y --no-remove docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
dockerd --validate --config-file /etc/docker/daemon.json

# The rollback timer runs this copy, so editing or moving the original is fine.
install -m 0700 "$0" "$SCRIPT_COPY"

# systemctl disable ignores masked units, so remove the boot links by hand before
# unmasking. Otherwise a crash between the two steps leaves Docker enabled.
rm -f /etc/systemd/system/multi-user.target.wants/docker.service \
  /etc/systemd/system/sockets.target.wants/docker.socket
trap 'systemctl mask docker.service docker.socket; rm -rf "$TMP_DIR"' EXIT
systemctl unmask docker.service docker.socket
systemctl disable --now docker.socket docker.service
for unit in docker.service docker.socket; do
  state="$(systemctl is-enabled "$unit" || true)"
  if [[ "$state" != disabled ]]; then
    echo "$unit is '$state' instead of disabled. Masking Docker without starting it." >&2
    exit 1
  fi
done
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Starting Docker on trial..."
systemctl stop "$TIMER.timer" 2> /dev/null || true
systemd-run --unit="$TIMER" --collect --on-active=10min \
  --timer-property=AccuracySec=1s --timer-property=RemainAfterElapse=no \
  /bin/bash "$SCRIPT_COPY" rollback
touch "$TRIAL_MARKER"

if ! timeout --kill-after=5s 90s systemctl start docker.service || ! docker_healthy || ! network_unchanged; then
  echo "Docker didn't start cleanly or changed the network. Rolling back now." >&2
  rollback || true
  exit 1
fi
record_network after

docker --version
docker compose version
docker buildx version
cat <<DONE

Docker is running on trial and stops itself in 10 minutes.
From another device on the tailnet, check that:
  - a new SSH session and an RDP session to Agra both work
  - something else on the home network is reachable through Agra
  - IPv4 and IPv6 internet access work with Agra as the exit node
  - after sudo docker run --rm -d -p 8080:80 nginx, port 8080 on Agra is refused
Then run: sudo $0 confirm
Check the same things again after the next reboot. The rules and routes from
before and after are in $LOG_DIR.
DONE
