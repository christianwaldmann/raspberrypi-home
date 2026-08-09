#!/usr/bin/env bash
set -euo pipefail

cd /app
git pull --ff-only
docker compose up -d
