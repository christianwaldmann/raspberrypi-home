#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?Usage: $0 <base-image.img>}"

# Source secrets from gitignored local file (validated before flashing)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "${SCRIPT_DIR}/.env.local" ]]; then
    set -a
    # shellcheck source=/dev/null
    source "${SCRIPT_DIR}/.env.local"
    set +a
fi
: "${STORAGEBOX_USERNAME:?Set STORAGEBOX_USERNAME in .env.local}"
: "${STORAGEBOX_HOSTNAME:?Set STORAGEBOX_HOSTNAME in .env.local}"
: "${SAMBA_PERSONAL_PASSWORD:?Set SAMBA_PERSONAL_PASSWORD in .env.local}"
: "${SAMBA_MUSIC_PASSWORD:?Set SAMBA_MUSIC_PASSWORD in .env.local}"
STORAGEBOX_KEY_PATH="${STORAGEBOX_KEY_PATH:-${HOME}/.ssh/storagebox}"

echo "Select device to flash:"
devices=$(lsblk -d -o NAME,SIZE,MODEL -n | grep -v "loop" | grep -v "ram")
device=$(echo "$devices" | fzf --height 40% | awk '{print $1}')
if [[ -z "$device" ]]; then
    echo "No device selected"
    exit 1
fi
echo "You selected $(lsblk -d -o NAME,SIZE,MODEL -n "/dev/${device}")"
echo
echo "WARNING: All data on /dev/${device} will be erased!"
read -r -p "Continue? (yes/no): " confirm
[[ "$confirm" == "yes" ]] || { echo "Aborted."; exit 1; }

# Flash image
sudo dd if="${IMAGE}" of="/dev/${device}" bs=4M status=progress
sudo sync
sudo udevadm settle

# Partition naming: mmcblk0p2 / nvme0n1p2 vs sda2
if [[ "$device" == mmcblk* || "$device" == nvme* ]]; then
    ROOT_PART="/dev/${device}p2"
else
    ROOT_PART="/dev/${device}2"
fi

# Write NoCloud seed + secrets onto the root partition
MOUNT_DIR="$(mktemp -d)"
trap 'sudo umount "${MOUNT_DIR}" 2>/dev/null || true; rmdir "${MOUNT_DIR}" 2>/dev/null || true' EXIT
sudo mount "${ROOT_PART}" "${MOUNT_DIR}"

sudo mkdir -p "${MOUNT_DIR}/var/lib/cloud/seed/nocloud-net"
sudo tee "${MOUNT_DIR}/var/lib/cloud/seed/nocloud-net/meta-data" > /dev/null <<EOF
instance-id: iid-$(date +%s)
local-hostname: raspberrypi
EOF
sudo cp "${SCRIPT_DIR}/user-data" "${MOUNT_DIR}/var/lib/cloud/seed/nocloud-net/user-data"

sudo install -d -m 700 "${MOUNT_DIR}/root/.ssh"
sudo install -m 600 -o root -g root "${STORAGEBOX_KEY_PATH}" "${MOUNT_DIR}/root/.ssh/storagebox"
sudo install -m 600 -o root -g root /dev/stdin "${MOUNT_DIR}/root/.env" <<EOF
STORAGEBOX_USERNAME=${STORAGEBOX_USERNAME}
STORAGEBOX_HOSTNAME=${STORAGEBOX_HOSTNAME}
SAMBA_PERSONAL_PASSWORD=${SAMBA_PERSONAL_PASSWORD}
SAMBA_MUSIC_PASSWORD=${SAMBA_MUSIC_PASSWORD}
EOF

sudo umount "${MOUNT_DIR}"
rmdir "${MOUNT_DIR}"

echo "Done! Next steps:"
echo "1. Connect disk to Raspberry Pi"
echo "2. Power on and wait ~2-3 min for cloud-init"
echo "3. ssh pi@raspberrypi"
