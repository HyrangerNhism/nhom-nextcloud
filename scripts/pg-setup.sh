#!/usr/bin/env bash
# Bai nhom - MSSV 2324802010390 - PostgreSQL cho Nextcloud tren may data-2324802010390
#  - DB nextcloud, user nextcloud (mat khau lay tu bien DBPASS, khong luu trong script)
#  - Chi lang nghe localhost + 10.10.20.20; chi cho may svc 10.10.20.10 ket noi
# Chay: sudo DBPASS=... bash pg-setup.sh
set -euo pipefail
: "${DBPASS:?Thieu DBPASS}"
SVC_IP=10.10.20.10
DATA_IP=10.10.20.20

echo "== 1. Cai PostgreSQL"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y postgresql >/dev/null
PGV=$(ls /etc/postgresql | sort -V | tail -1)
CONF=/etc/postgresql/$PGV/main
echo "   PostgreSQL $PGV"

echo "== 2. Chi lang nghe localhost + $DATA_IP"
sed -i "s/^#\?listen_addresses *=.*/listen_addresses = 'localhost,$DATA_IP'/" "$CONF/postgresql.conf"
grep -q "nextcloud nextcloud $SVC_IP/32" "$CONF/pg_hba.conf" || \
  echo "host    nextcloud       nextcloud       $SVC_IP/32          scram-sha-256" >> "$CONF/pg_hba.conf"

echo "== 3. Tao user + database nextcloud"
if sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='nextcloud'" | grep -q 1; then
  echo "ALTER ROLE nextcloud WITH LOGIN PASSWORD :'pass';" | sudo -u postgres psql -q -v pass="$DBPASS"
else
  echo "CREATE ROLE nextcloud WITH LOGIN PASSWORD :'pass';" | sudo -u postgres psql -q -v pass="$DBPASS"
fi
sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='nextcloud'" | grep -q 1 || \
  sudo -u postgres createdb -O nextcloud -E UTF8 -T template0 nextcloud
systemctl restart postgresql
systemctl enable postgresql >/dev/null

echo "== 4. ufw: 5432 chi tu svc"
ufw allow from $SVC_IP to any port 5432 proto tcp comment 'PostgreSQL chi cho svc'
ufw status numbered
ss -tlnp | grep 5432
