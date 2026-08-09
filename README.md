# raspberrypi-home

Home-server app config for the Raspberry Pi: samba via docker-compose + STORAGEBOX backup.

## Flash a new SD card

```bash
./scripts/flash.sh /path/to/base-image.img
```

Flash writes the cloud-init seed (`user-data`) and your secrets onto the SD card. On first boot the Pi clones this repo to `/app` and runs `setup.sh`.

Before flashing, `.env.local` must also contain `WIFI_SSID`, `WIFI_PASSWORD`, and optionally `SSH_PUBLIC_KEY_PATH` (defaults to `~/.ssh/id_rsa.pub`). These are rendered into the cloud-init seed and a NetworkManager keyfile at flash time and are never committed.

## Update config on the Pi

```bash
./scripts/update-config.sh
```

## Secrets (never committed)

Create `.env.local` (gitignored) in this repo:

```
STORAGEBOX_USERNAME=...
STORAGEBOX_HOSTNAME=...
SAMBA_PERSONAL_PASSWORD=...
SAMBA_MUSIC_PASSWORD=...
WIFI_SSID=...
WIFI_PASSWORD=...
SSH_PUBLIC_KEY_PATH=...
```

The storagebox SSH key is read from `~/.ssh/storagebox` (override with `STORAGEBOX_KEY_PATH`).
