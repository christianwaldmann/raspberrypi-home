#!/usr/bin/env bash
set -euo pipefail

chown -R pi:pi /app
cp /root/.env /app/config/.env
chown pi:pi /app/config/.env
chmod 600 /app/config/.env

cd /app/config
docker compose up -d

echo '30 2 * * * root /app/config/backup.sh >> /var/log/backup.log 2>&1' >> /etc/crontab

echo 'cd /app/config' >> /etc/profile
