# raspberrypi-home

Home-server app config for the Raspberry Pi: samba, Pi-hole, Gitea and Caddy via docker-compose + STORAGEBOX backup.

## Layout

- `scripts/` — laptop-side tools you run on your computer: `flash.sh`, `update-config.sh`
- `config/` — the app that runs on the Pi (cloned to `/app`, so it lives at `/app/config`): `docker-compose.yaml`, `Caddyfile`, `setup.sh`, `backup.sh`, `update-config.sh`
- `bootstrap/` — first-boot templates rendered by `flash.sh`: `user-data.tpl`, `homewifi.nmconnection.tpl`

## Flash a new SD card

```bash
./scripts/flash.sh [path/to/base-image.img]
```

Without an argument, picks an image from the latest [raspberrypi-base-image](https://github.com/christianwaldmann/raspberrypi-base-image) release via fzf and caches it in `~/.cache/raspberrypi-home`.

Flash writes the cloud-init seed and your secrets onto the SD card. On first boot the Pi clones this repo to `/app` and runs `config/setup.sh`.

Before flashing, `.env.local` must also contain `WIFI_SSID`, `WIFI_PASSWORD`, and optionally `SSH_PUBLIC_KEY_PATH` (defaults to `~/.ssh/id_rsa.pub`). These are rendered into the cloud-init seed and a NetworkManager keyfile at flash time and are never committed.

## Update config on the Pi

```bash
./scripts/update-config.sh
```

This SSHes into the Pi and runs `config/update-config.sh` in `/app/config` (git pull + `docker compose up -d`).

When a new secret was added, first add it to `/app/config/.env` on the Pi (it is only written at flash time).

## Pi-hole

Web UI: `http://pihole.internal/admin`, login with `PIHOLE_PASSWORD`. To use it for the whole network, set the Pi's IP as DNS server in your router.

## Gitea

Web UI: `http://gitea.internal`. On first start, create the admin account on the install page (under "Administrator Account Settings"); registration is disabled. SSH clone URLs use port 2222.

## Service names

Caddy serves the web UIs as `<service>.internal` on port 80. The names only resolve on devices that use Pi-hole as DNS server. To add a service, add its name to `FTLCONF_misc_dnsmasq_lines` in `docker-compose.yaml` and a block to the `Caddyfile`. DNS records for other devices can be added in the Pi-hole UI.

## Secrets (never committed)

Create `.env.local` (gitignored) in this repo:

```
STORAGEBOX_USERNAME=...
STORAGEBOX_HOSTNAME=...
SAMBA_PERSONAL_PASSWORD=...
SAMBA_MUSIC_PASSWORD=...
PIHOLE_PASSWORD=...
PI_IP=...
WIFI_SSID=...
WIFI_PASSWORD=...
SSH_PUBLIC_KEY_PATH=...
```

The storagebox SSH key is read from `~/.ssh/storagebox` (override with `STORAGEBOX_KEY_PATH`).
