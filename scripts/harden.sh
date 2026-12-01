#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - bao mat he thong (muc 6.6) cho svc va data
#  - Tu dong cai ban va bao mat (unattended-upgrades)
#  - Fail2ban bao ve SSH (cam 1 gio sau 5 lan sai trong 10 phut)
#  - Tat dich vu khong dung
# Chay: sudo bash harden.sh
set -euo pipefail

echo "== 1. Cap nhat + tu dong cai ban va bao mat"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get -y upgrade >/dev/null
DEBIAN_FRONTEND=noninteractive apt-get install -y unattended-upgrades fail2ban >/dev/null
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
systemctl enable --now unattended-upgrades >/dev/null
unattended-upgrade --dry-run 2>&1 | tail -2 || true

echo "== 2. Fail2ban cho SSH"
cat > /etc/fail2ban/jail.d/10-sshd.local <<'EOF'
# Bai nhom - MSSV 2324802010390
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 5
# khong tu cam may quan tri trong mang VPN Tailscale
ignoreip = 127.0.0.1/8 100.64.0.0/10

[sshd]
enabled = true
port    = 22
backend = systemd
EOF
systemctl enable --now fail2ban >/dev/null
systemctl restart fail2ban
sleep 2
fail2ban-client status sshd

echo "== 3. Tat dich vu khong dung"
for s in ModemManager multipathd snapd.socket snapd; do
  if systemctl list-unit-files | grep -q "^$s"; then
    systemctl disable --now "$s" >/dev/null 2>&1 || true
    echo "   da tat $s"
  fi
done

echo "== 4. Cac cong dang mo"
ss -tlnp
