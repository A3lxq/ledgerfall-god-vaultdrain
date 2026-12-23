#!/usr/bin/env bash
# remote-provision.sh — runs INSIDE the guest (invoked by provision.sh
# over SSH as ctfbuilder, with sudo). Native build: installs the same
# Foundry toolchain this box's own Dockerfile installs, builds the same
# GodVault.sol, and runs Anvil + flagd.py as systemd services --
# a direct translation of docker/entrypoint.sh. Idempotent.
#
# Flags are STATIC (same convention as every other VM on this
# platform): derived once from a fixed release secret at provisioning
# time, baked into this image via flagd's systemd Environment= line --
# not a per-deployment secret like the Docker build. Reuses the box's
# own real flagd.py + generate_flags.py verbatim (scp'd in by
# provision.sh), so there's exactly one place the app logic lives.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in (never hardcode it here -- this script is public)}"
SVC_USER="svc_godvault"
SVC_PASSWORD="Capstone-Drain-1!"  # fixed/narrative -- matches the Docker build exactly

flag() { CTF_SECRET="$RELEASE_SECRET" python3 /tmp/generate_flags.py "$1"; }

echo "[*] Initializing Ledgerfall Labs GodVault unit..."

echo "== Installing Foundry (forge/anvil/cast) =="
if [ ! -x "$HOME/.foundry/bin/foundryup" ]; then
  curl -L https://foundry.paradigm.xyz | bash
fi
export PATH="$HOME/.foundry/bin:$PATH"
foundryup

echo "== Building GodVault.sol with forge =="
sudo mkdir -p /opt/build/src /opt/out /opt/src
sudo cp /tmp/src/GodVault.sol /opt/build/src/GodVault.sol
sudo tee /opt/build/foundry.toml >/dev/null <<'EOF'
[profile.default]
src = "src"
out = "out"
libs = []
EOF
sudo chown -R "$(id -u):$(id -g)" /opt/build /opt/out
(cd /opt/build && "$HOME/.foundry/bin/forge" build)
sudo cp -r /opt/build/out/* /opt/out/
sudo cp /tmp/src/GodVault.sol /opt/src/GodVault.sol

echo "== Python venv for flagd (web3 + flask) =="
sudo python3 -m venv /opt/venv
sudo /opt/venv/bin/pip install --quiet web3 flask
sudo cp /tmp/flagd.py /opt/flagd.py
sudo cp /tmp/generate_flags.py /opt/generate_flags.py

echo "== systemd unit for anvil =="
FOUNDRY_BIN_DIR="$HOME/.foundry/bin"
sudo tee /etc/systemd/system/anvil.service >/dev/null <<EOF
[Unit]
Description=Ledgerfall local Anvil devnet
After=network.target

[Service]
ExecStart=${FOUNDRY_BIN_DIR}/anvil --host 0.0.0.0 --port 8545 --gas-limit 60000000
Restart=always
StandardOutput=append:/opt/anvil.log
StandardError=append:/opt/anvil.log
User=root

[Install]
WantedBy=multi-user.target
EOF

echo "== systemd unit for flagd =="
sudo tee /etc/systemd/system/flagd.service >/dev/null <<EOF
[Unit]
Description=Ledgerfall flagd (deploys GodVault + serves flags)
After=anvil.service
Requires=anvil.service

[Service]
Environment=CTF_SECRET=${RELEASE_SECRET}
ExecStart=/opt/venv/bin/python3 /opt/flagd.py
Restart=always
RestartSec=3
User=root
StandardOutput=append:/opt/flagd.log
StandardError=append:/opt/flagd.log

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable anvil flagd
sudo systemctl restart anvil
sleep 2
sudo systemctl restart flagd

echo "== ${SVC_USER} account (also the SSH foothold) =="
sudo id -u "$SVC_USER" >/dev/null 2>&1 || sudo useradd -m -s /bin/bash "$SVC_USER"
echo "${SVC_USER}:${SVC_PASSWORD}" | sudo chpasswd

HOME_DIR="/home/${SVC_USER}"
flag 6 | sudo tee "$HOME_DIR/user.txt" >/dev/null

sudo tee "$HOME_DIR/notes.txt" >/dev/null <<EOF
To-do:
- Stop reusing the GodVault deploy account's password for this
  shell account's own login.
- Ops gave me passwordless sudo on 'nano' ages ago so I could patch
  config snippets without bugging IT for root. Never got around to
  asking for anything narrower.

Flag 7: $(flag 7)
EOF
sudo chown -R "$SVC_USER:$SVC_USER" "$HOME_DIR"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

echo "== A root-only log, reachable via the 'nano' GTFOBins trick (flag 8) =="
sudo mkdir -p /var/log
sudo tee /var/log/ledgerfall_ops.log >/dev/null <<EOF
[ops] GodVault flagged for the independent audit the moment Wren's
      engagement started -- combines two bug classes already found
      elsewhere in this audit, in a single function this time
[ops] ${SVC_USER} password unchanged since provisioning

Flag 8: $(flag 8)
EOF
sudo chown root:root /var/log/ledgerfall_ops.log
sudo chmod 600 /var/log/ledgerfall_ops.log

echo "== sudoers: ${SVC_USER} may run 'nano' as root, no password =="
echo "${SVC_USER} ALL=(ALL) NOPASSWD: /usr/bin/nano" | sudo tee /etc/sudoers.d/${SVC_USER} >/dev/null
sudo chmod 440 /etc/sudoers.d/${SVC_USER}

echo "== Post-escalation checkpoint (flag 9) + final root flag (flag 10) =="
sudo mkdir -p /root
sudo tee /root/audit_notes.txt >/dev/null <<EOF
This is the last contract in the engagement. Nobody got to it before
you did.

Flag 9: $(flag 9)
EOF
sudo chmod 600 /root/audit_notes.txt

flag 10 | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

echo "== Enabling SSH password auth for ${SVC_USER} only (everyone else stays key-only) =="
sudo tee /etc/ssh/sshd_config.d/90-svc-godvault-password-auth.conf >/dev/null <<EOF
Match User ${SVC_USER}
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-svc-godvault-password-auth.conf
sudo sshd -t

sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Done."
