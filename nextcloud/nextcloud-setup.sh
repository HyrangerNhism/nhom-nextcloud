#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - cai Nextcloud bang Docker Compose tren svc-2324802010390
# Chay: sudo DBPASS=... bash nextcloud-setup.sh   (cung DBPASS da dung cho pg-setup.sh)
# Can 2 file compose.yml va .env.example nam cung thu muc voi script nay.
set -euo pipefail
: "${DBPASS:?Thieu DBPASS}"
SRC="$(cd "$(dirname "$0")" && pwd)"
DIR=/opt/nextcloud

echo "== 1. Cai Docker"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io docker-compose-v2 postgresql-client >/dev/null
systemctl enable --now docker >/dev/null

echo "== 2. Kiem tra ket noi CSDL tren may data"
PGPASSWORD="$DBPASS" psql -h 10.10.20.20 -U nextcloud -d nextcloud -c 'select version();' -tA

echo "== 3. Tao $DIR va .env"
mkdir -p "$DIR"
cp "$SRC/compose.yml" "$SRC/.env.example" "$DIR/"
if [ ! -f "$DIR/.env" ]; then
  cat > "$DIR/.env" <<EOF
POSTGRES_PASSWORD=$DBPASS
NC_ADMIN_USER=ncadmin
NC_ADMIN_PASS=$(openssl rand -hex 12)
REDIS_PASS=$(openssl rand -hex 16)
NC_DOMAIN=${NC_DOMAIN:-drive.example.id.vn}
EOF
fi
chmod 600 "$DIR/.env"

echo "== 4. Khoi dong Nextcloud (lan dau mat 2-5 phut)"
cd "$DIR"
docker compose pull -q
docker compose up -d
for i in $(seq 1 60); do
  if docker compose exec -T -u www-data app php occ status 2>/dev/null | grep -q 'installed: true'; then
    break
  fi
  sleep 10
done
docker compose exec -T -u www-data app php occ status

echo "== 5. Cau hinh them"
occ() { docker compose exec -T -u www-data app php occ "$@"; }
occ background:cron
occ config:system:set default_phone_region --value=VN
occ config:system:set maintenance_window_start --type=integer --value=1
occ config:system:set memcache.local --value='\OC\Memcache\APCu' || true
occ db:add-missing-indices || true

echo
echo "== XONG. Tai khoan quan tri Nextcloud:"
grep -E '^NC_ADMIN_(USER|PASS)=' "$DIR/.env"
echo "(mat khau nam trong $DIR/.env - doi mat khau sau khi dang nhap lan dau)"
docker compose ps
ss -tlnp | grep 8080
