#!/usr/bin/env bash
set -euo pipefail

install -d -m 700 /root/.ssh
if [[ -f /root/.ssh/storagebox ]]; then
    chmod 600 /root/.ssh/storagebox
fi

chmod 600 /root/.env

# Pi user owns /app so `git pull` in update-config.sh works (cloud-init clones as root)
chown -R pi:pi /app

cp /root/.env /app/.env
chown pi:pi /app/.env
chmod 600 /app/.env

cd /app
docker compose up -d

if ! grep -q '/app/backup.sh' /etc/crontab; then
    echo '30 2 * * * root /app/backup.sh >> /var/log/backup.log 2>&1' >> /etc/crontab
fi

# Convenience: cd into /app on login
grep -qxF 'cd /app' /etc/profile || echo 'cd /app' >> /etc/profile
