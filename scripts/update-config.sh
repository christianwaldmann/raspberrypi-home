#!/usr/bin/env bash
set -euo pipefail

PI_HOST="${PI_HOST:-pi@raspberrypi}"
ssh "${PI_HOST}" 'cd /app && ./update-config.sh'
