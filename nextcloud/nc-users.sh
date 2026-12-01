#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - tao nguoi dung Nextcloud (muc 6.3)
#  - 10 tai khoan nguoi dung (nhom "nguoidung"), han muc 2 GB/nguoi
#  - 1 tai khoan dung thu cho giang vien (nhom "giangvien"), han muc 5 GB
#  - Tai khoan quan tri ncadmin tach rieng (da co tu luc cai)
#  - Mat khau ngau nhien, luu trong /opt/nextcloud/nc-users.csv (chmod 600, KHONG dua len GitHub)
# Chay: sudo bash nc-users.sh  [file danh sach]  (moi dong: username;Ten hien thi)
set -euo pipefail
cd /opt/nextcloud
LIST="${1:-}"
OUT=/opt/nextcloud/nc-users.csv
QUOTA_USER="2 GB"
QUOTA_GV="5 GB"

occ() { docker compose exec -T -u www-data app php occ "$@"; }

if [ -z "$LIST" ]; then
  LIST=$(mktemp)
  cat > "$LIST" <<'EOF'
tv01;Thanh vien 01
tv02;Thanh vien 02
tv03;Thanh vien 03
tv04;Thanh vien 04
user05;Nguoi dung 05
user06;Nguoi dung 06
user07;Nguoi dung 07
user08;Nguoi dung 08
user09;Nguoi dung 09
user10;Nguoi dung 10
EOF
fi

occ group:add nguoidung >/dev/null 2>&1 || true
occ group:add giangvien >/dev/null 2>&1 || true
# Han muc mac dinh cho moi tai khoan moi
occ config:app:set files default_quota --value="$QUOTA_USER"

[ -f "$OUT" ] || echo "username;display_name;password;quota" > "$OUT"
chmod 600 "$OUT"

add_user() {
  local u="$1" name="$2" group="$3" quota="$4"
  if occ user:info "$u" >/dev/null 2>&1; then
    echo "   - $u da ton tai, bo qua"
    return
  fi
  local pw; pw="$(openssl rand -base64 12 | tr -d '/+=' | cut -c1-14)Aa1!"
  OC_PASS="$pw" docker compose exec -T -u www-data -e OC_PASS app \
    php occ user:add --password-from-env --display-name="$name" --group="$group" "$u" >/dev/null
  occ user:setting "$u" files quota "$quota"
  echo "$u;$name;$pw;$quota" >> "$OUT"
  echo "   + $u ($quota)"
}

echo "== Tao 10 nguoi dung"
while IFS=';' read -r u name <&3; do
  [ -z "$u" ] && continue
  add_user "$u" "$name" nguoidung "$QUOTA_USER"
done 3< "$LIST"

echo "== Tao tai khoan giang vien"
add_user giangvien "Giang vien (dung thu)" giangvien "$QUOTA_GV"

echo "== Danh sach"
occ user:list
echo
echo "Mat khau da luu trong $OUT (chi root doc duoc). Xem bang: sudo cat $OUT"
