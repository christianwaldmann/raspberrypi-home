#!/usr/bin/env bash
set -euo pipefail

PI_HOST="${PI_HOST:-pi@raspberrypi-home}"
ssh "${PI_HOST}" 'cd /app/config && ./update-config.sh'
