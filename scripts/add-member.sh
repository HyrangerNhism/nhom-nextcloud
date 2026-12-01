#!/usr/bin/env bash
# Bai nhom - tao tai khoan sudo cho thanh vien (dang nhap SSH bang khoa, qua Tailscale)
# Chay tren CA svc VA data:
#   sudo bash add-member.sh <username> "<noi dung file id_ed25519.pub>"
# Vi du:
#   sudo bash add-member.sh minh "ssh-ed25519 AAAAC3Nza... minh@laptop"
set -euo pipefail
U="${1:-}"; KEY="${2:-}"
if [ -z "$U" ] || [ -z "$KEY" ]; then
  echo "Cach dung: sudo bash $0 <username> \"<khoa cong khai ssh-ed25519 ...>\""; exit 1
fi
[[ "$U" =~ ^[a-z][a-z0-9_-]{1,30}$ ]] || { echo "Username chi gom chu thuong, so, - _"; exit 1; }
[[ "$KEY" =~ ^ssh-(ed25519|rsa)\  ]] || { echo "Khoa khong hop le (phai bat dau bang ssh-ed25519)"; exit 1; }

if id "$U" >/dev/null 2>&1; then
  echo "- $U da ton tai, chi cap nhat khoa"
else
  adduser --disabled-password --gecos "" "$U" >/dev/null
  echo "+ Da tao $U"
fi
usermod -aG sudo "$U"

install -d -m 700 -o "$U" -g "$U" /home/"$U"/.ssh
AK=/home/"$U"/.ssh/authorized_keys
touch "$AK"; grep -qxF "$KEY" "$AK" || echo "$KEY" >> "$AK"
chown "$U":"$U" "$AK"; chmod 600 "$AK"

# Mat khau tam de dung sudo; bat buoc doi o lan dang nhap dau
PW="$(openssl rand -base64 12 | tr -d '/+=' | cut -c1-12)"
echo "$U:$PW" | chpasswd
chage -d 0 "$U"

echo
echo "== Xong tren $(hostname). Gui RIENG cho $U (Zalo):"
echo "   Mat khau sudo tam: $PW   (lan SSH dau se bi bat doi)"
echo "   Lenh dang nhap: ssh $U@$(tailscale ip -4 2>/dev/null | head -1)"
