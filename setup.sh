#!/usr/bin/env bash
set -euo pipefail

install -d -m 700 /root/.ssh
if [[ -f /root/.ssh/storagebox ]]; then
    chmod 600 /root/.ssh/storagebox
fi

cp /root/.env /app/.env
chmod 600 /app/.env

cd /app
docker compose up -d

if ! grep -q '/app/backup' /etc/crontab; then
    echo '30 2 * * * root /app/backup >> /var/log/backup.log 2>&1' >> /etc/crontab
fi
