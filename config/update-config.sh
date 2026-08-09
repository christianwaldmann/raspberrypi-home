#!/usr/bin/env bash
set -euo pipefail

cd /app/config
git pull --ff-only
docker compose up -d
