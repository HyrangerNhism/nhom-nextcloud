#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - cau hinh may du lieu data-2324802010390
#  - ens34 (vung du lieu, Data-Net): 10.10.20.20/24, gateway 10.10.20.10 (svc lam NAT)
#  - ufw: mac dinh chan vao; 22 chi tu svc 10.10.20.10 (tam thoi, sau doi sang Tailscale)
#  - SSH chi dung khoa, cam root
#  - Mo rong LVM / len het o dia
# Chay: sudo bash data-setup.sh
set -euo pipefail
ADMIN_USER="${SUDO_USER:-tuan}"

echo "== 0. Mo rong o dia /"
lvextend -l +100%FREE -r /dev/ubuntu-vg/ubuntu-lv || true
df -h /

echo "== 1. SSH chi dung khoa"
AUTH="/home/$ADMIN_USER/.ssh/authorized_keys"
if [ -s "$AUTH" ]; then
  cat > /etc/ssh/sshd_config.d/10-hardening.conf <<EOF
# Bai nhom - MSSV 2324802010390
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
EOF
  rm -f /etc/ssh/sshd_config.d/50-cloud-init.conf
  sshd -t && systemctl restart ssh
  sshd -T | grep -E '^(passwordauthentication|permitrootlogin) '
else
  echo "   !! $AUTH chua co khoa -> CHUA tat mat khau"
fi

echo "== 2. ufw"
apt-get install -y ufw >/dev/null
ufw default deny incoming
ufw default allow outgoing
ufw allow from 10.10.20.10 to any port 22 proto tcp comment 'SSH chi tu svc (tam thoi, sau doi sang Tailscale)'
ufw --force enable
ufw status verbose

echo "== 3. Kiem tra mang"
ip -4 -br addr
ip route
ping -c 2 8.8.8.8
