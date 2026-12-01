#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - cau hinh may dich vu svc-2324802010390
#  - ens34 (vung dich vu, VPS-Net): 192.168.100.30/24, gateway 192.168.100.2
#  - ens35 (vung du lieu, Data-Net): 10.10.20.10/24
#  - svc lam cong NAT cho vung du lieu 10.10.20.0/24 (may data ra Internet qua svc)
#  - ufw: mac dinh chan vao; 22 tu mang ao; cho phep chuyen tiep data -> Internet
#  - SSH chi dung khoa, cam root
#  - Mo rong LVM / len het o dia
# Chay: sudo bash svc-setup.sh
set -euo pipefail

WAN=ens34
LAN=ens35
WAN_IP=192.168.100.30/24
WAN_GW=192.168.100.2
LAN_IP=10.10.20.10/24
LAN_NET=10.10.20.0/24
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

echo "== 2. ufw + NAT cho vung du lieu"
apt-get install -y ufw >/dev/null
sed -i 's/^DEFAULT_FORWARD_POLICY=.*/DEFAULT_FORWARD_POLICY="DROP"/' /etc/default/ufw
sed -i 's|^#\?net/ipv4/ip_forward=.*|net/ipv4/ip_forward=1|' /etc/ufw/sysctl.conf
grep -q '^net/ipv4/ip_forward=1' /etc/ufw/sysctl.conf || echo 'net/ipv4/ip_forward=1' >> /etc/ufw/sysctl.conf
if ! grep -q 'MSSV 2324802010390 NAT' /etc/ufw/before.rules; then
  tmp=$(mktemp)
  cat > "$tmp" <<EOF
# MSSV 2324802010390 NAT: vung du lieu ra Internet qua svc
*nat
:POSTROUTING ACCEPT [0:0]
-A POSTROUTING -s $LAN_NET -o $WAN -j MASQUERADE
COMMIT

EOF
  cat /etc/ufw/before.rules >> "$tmp"
  cat "$tmp" > /etc/ufw/before.rules
  rm -f "$tmp"
fi
ufw default deny incoming
ufw default allow outgoing
ufw allow from 192.168.100.0/24 to any port 22 proto tcp comment 'SSH tu mang ao (tam thoi, sau doi sang Tailscale)'
ufw route allow in on $LAN out on $WAN from $LAN_NET comment 'data -> Internet qua NAT'
ufw --force enable
ufw status verbose

echo "== 3. IP tinh"
mkdir -p /etc/cloud/cloud.cfg.d
echo "network: {config: disabled}" > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
rm -f /etc/netplan/50-cloud-init.yaml
cat > /etc/netplan/01-static.yaml <<EOF
# svc-2324802010390 - MSSV 2324802010390
network:
  version: 2
  ethernets:
    $WAN:
      dhcp4: false
      addresses: [$WAN_IP]
      routes:
        - to: default
          via: $WAN_GW
      nameservers:
        addresses: [192.168.100.2, 8.8.8.8]
    $LAN:
      dhcp4: false
      addresses: [$LAN_IP]
EOF
chmod 600 /etc/netplan/01-static.yaml
echo "   -> netplan apply: phien SSH cu se ngat, hay ssh lai vao 192.168.100.30"
netplan apply
ip -4 addr show
