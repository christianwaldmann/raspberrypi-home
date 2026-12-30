#!/usr/bin/env bash
set -euo pipefail

set -a
# shellcheck source=/dev/null
source /app/config/.env
set +a

rsync \
  -e "ssh -p 23 -i /root/.ssh/storagebox -o StrictHostKeyChecking=no" \
  --recursive \
  --delete \
  /shares/ \
  "${STORAGEBOX_USERNAME}"@"${STORAGEBOX_HOSTNAME}":/home/backups/raspberrypi-home

rsync \
  -e "ssh -p 23 -i /root/.ssh/storagebox -o StrictHostKeyChecking=no" \
  --archive \
  --delete \
  --exclude '/pihole/pihole-FTL.db*' \
  /data/ \
  "${STORAGEBOX_USERNAME}"@"${STORAGEBOX_HOSTNAME}":/home/backups/raspberrypi-home-data
