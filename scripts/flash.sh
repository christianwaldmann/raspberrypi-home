#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_IMAGE_REPO="christianwaldmann/raspberrypi-base-image"
CACHE_DIR="${HOME}/.cache/raspberrypi-home"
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
: "${PIHOLE_PASSWORD:?Set PIHOLE_PASSWORD in .env.local}"
: "${PI_IP:?Set PI_IP in .env.local}"
STORAGEBOX_KEY_PATH="${STORAGEBOX_KEY_PATH:-${HOME}/.ssh/storagebox}"
: "${WIFI_SSID:?Set WIFI_SSID in .env.local}"
: "${WIFI_PASSWORD:?Set WIFI_PASSWORD in .env.local}"
SSH_PUBLIC_KEY_PATH="${SSH_PUBLIC_KEY_PATH:-${HOME}/.ssh/id_rsa.pub}"
SSH_PUBKEY="$(cat "${SSH_PUBLIC_KEY_PATH}")"
[[ -n "${SSH_PUBKEY}" ]] || { echo "No SSH public key found at ${SSH_PUBLIC_KEY_PATH}" >&2; exit 1; }
command -v envsubst >/dev/null 2>&1 || { echo "envsubst (gettext) is required" >&2; exit 1; }
command -v gh >/dev/null 2>&1 || { echo "gh CLI is required" >&2; exit 1; }

if [[ $# -ge 1 ]]; then
    IMAGE="$1"
    [[ -f "${IMAGE}" ]] || { echo "No such file: ${IMAGE}" >&2; exit 1; }
else
    menu=$(mktemp)
    while IFS=$'\t' read -r name id; do
        printf '%s\t%s\n' "${name}" "${id}" >> "${menu}"
    done < <(gh api "repos/${BASE_IMAGE_REPO}/releases/latest" \
        --jq '.assets[] | [.name, .id] | @tsv')

    selection=$(fzf --height 60% --with-nth=1 --delimiter='\t' < "${menu}") || exit 1
    rm -f "${menu}"
    [[ -n "${selection}" ]] || { echo "No image selected"; exit 1; }
    asset_name="${selection%%$'\t'*}"
    asset_id="${selection##*$'\t'}"

    mkdir -p "${CACHE_DIR}"
    IMAGE="${CACHE_DIR}/${asset_name}"
    if [[ ! -f "${IMAGE}" ]]; then
        echo "Downloading ${asset_name}"
        gh api "repos/${BASE_IMAGE_REPO}/releases/assets/${asset_id}" \
            -H "Accept: application/octet-stream" > "${IMAGE}"
    fi
fi

echo "Selected image: ${IMAGE}"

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

# Release assets are xz-compressed; decompress on the fly while flashing
if [[ "${IMAGE}" == *.xz ]]; then
    sudo sh -c "xzcat '${IMAGE}' | dd of='/dev/${device}' bs=4M status=progress"
else
    sudo dd if="${IMAGE}" of="/dev/${device}" bs=4M status=progress
fi
sudo sync
sudo udevadm settle

# Partition naming: mmcblk0p1 / nvme0n1p1 vs sda1
if [[ "$device" == mmcblk* || "$device" == nvme* ]]; then
    BOOT_PART="/dev/${device}p1"
    ROOT_PART="/dev/${device}p2"
else
    BOOT_PART="/dev/${device}1"
    ROOT_PART="/dev/${device}2"
fi

BOOT_MOUNT="$(mktemp -d)"
ROOT_MOUNT="$(mktemp -d)"
cleanup() {
    sudo umount "${ROOT_MOUNT}" 2>/dev/null || true
    sudo umount "${BOOT_MOUNT}" 2>/dev/null || true
    rm -f "${USER_DATA:-}" 2>/dev/null || true
    rm -f "${WIFI_CONN:-}" 2>/dev/null || true
    rmdir "${ROOT_MOUNT}" 2>/dev/null || true
    rmdir "${BOOT_MOUNT}" 2>/dev/null || true
}
trap cleanup EXIT

# Render seed + WiFi config from templates (no secrets in git). The seed must
# live on /boot/firmware: raspios's seedfrom overrides any other location.
USER_DATA="$(mktemp)"
export WIFI_SSID WIFI_PASSWORD SSH_PUBKEY
# shellcheck disable=SC2016
envsubst '$WIFI_SSID $WIFI_PASSWORD $SSH_PUBKEY' \
  < "${SCRIPT_DIR}/bootstrap/user-data.tpl" > "${USER_DATA}"

WIFI_CONN="$(mktemp)"
# shellcheck disable=SC2016
envsubst '$WIFI_SSID $WIFI_PASSWORD' \
  < "${SCRIPT_DIR}/bootstrap/homewifi.nmconnection.tpl" > "${WIFI_CONN}"

sudo mount "${BOOT_PART}" "${BOOT_MOUNT}"
sudo tee "${BOOT_MOUNT}/meta-data" > /dev/null <<EOF
dsmode: local
instance-id: iid-$(date +%s)
local-hostname: raspberrypi-home
EOF
sudo cp "${USER_DATA}" "${BOOT_MOUNT}/user-data"

# WiFi regulatory domain (needed for the wireless adapter to be usable)
sudo sed -i -e 's/\s*cfg80211.ieee80211_regdom=\S*//' \
    -e '1s/\(.*\)/\1 cfg80211.ieee80211_regdom=DE/' "${BOOT_MOUNT}/cmdline.txt"

sudo umount "${BOOT_MOUNT}"

sudo mount "${ROOT_PART}" "${ROOT_MOUNT}"

sudo install -d -m 700 "${ROOT_MOUNT}/root/.ssh"
sudo install -m 600 -o root -g root "${STORAGEBOX_KEY_PATH}" "${ROOT_MOUNT}/root/.ssh/storagebox"
sudo install -m 600 -o root -g root /dev/stdin "${ROOT_MOUNT}/root/.env" <<EOF
STORAGEBOX_USERNAME=${STORAGEBOX_USERNAME}
STORAGEBOX_HOSTNAME=${STORAGEBOX_HOSTNAME}
SAMBA_PERSONAL_PASSWORD=${SAMBA_PERSONAL_PASSWORD}
SAMBA_MUSIC_PASSWORD=${SAMBA_MUSIC_PASSWORD}
PIHOLE_PASSWORD=${PIHOLE_PASSWORD}
PI_IP=${PI_IP}
EOF

# WiFi connection as an NM keyfile (netplan/cloud-init wifi is broken on this
# image: the NM renderer drops the psk, the networkd renderer needs
# systemd-networkd which raspios doesn't run)
sudo install -d -m 700 "${ROOT_MOUNT}/etc/NetworkManager/system-connections"
sudo install -m 600 -o root -g root "${WIFI_CONN}" \
  "${ROOT_MOUNT}/etc/NetworkManager/system-connections/homewifi.nmconnection"

sudo tee "${ROOT_MOUNT}/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg" > /dev/null <<'EOF'
network: {config: disabled}
EOF

# Pre-enable the WiFi radio: the base image ships WirelessEnabled=false, which
# would keep NetworkManager from using the flashed keyfile
sudo tee "${ROOT_MOUNT}/var/lib/NetworkManager/NetworkManager.state" > /dev/null <<'EOF'
[main]
WirelessEnabled=true
EOF

sudo umount "${ROOT_MOUNT}"

echo "Done! Next steps:"
echo "1. Connect disk to Raspberry Pi"
echo "2. Power on and wait ~2-3 min for cloud-init"
echo "3. ssh pi@raspberrypi-home"
