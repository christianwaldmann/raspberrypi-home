#!/usr/bin/env bash
set -euo pipefail

install -d -m 700 /root/.ssh
if [[ -f /root/.ssh/storagebox ]]; then
    chmod 600 /root/.ssh/storagebox
fi

chmod 600 /root/.env

# Pi user owns /app so `git pull` in update-config.sh works (cloud-init clones as root)
chown -R pi:pi /app

cp /root/.env /app/config/.env
chown pi:pi /app/config/.env
chmod 600 /app/config/.env

cd /app/config
docker compose up -d

if ! grep -q '/app/config/backup.sh' /etc/crontab; then
    echo '30 2 * * * root /app/config/backup.sh >> /var/log/backup.log 2>&1' >> /etc/crontab
fi

# Convenience: cd into /app/config on login
grep -qxF 'cd /app/config' /etc/profile || echo 'cd /app/config' >> /etc/profile
