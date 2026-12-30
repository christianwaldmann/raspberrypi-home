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

# Separate target dir: the --delete above would remove it from raspberrypi-home.
# --archive keeps permissions, which the git hooks need after a restore.
rsync \
  -e "ssh -p 23 -i /root/.ssh/storagebox -o StrictHostKeyChecking=no" \
  --archive \
  --delete \
  /data/gitea/ \
  "${STORAGEBOX_USERNAME}"@"${STORAGEBOX_HOSTNAME}":/home/backups/raspberrypi-home-gitea
