# raspberrypi-home

Home-server app config for the Raspberry Pi: samba, Pi-hole, Gitea and Caddy via docker-compose + STORAGEBOX backup.

## Layout

- `scripts/` — laptop-side tools you run on your computer: `flash.sh`, `update-config.sh`
- `config/` — the app that runs on the Pi (cloned to `/app`, so it lives at `/app/config`): `docker-compose.yaml`, `Caddyfile`, `setup.sh`, `backup.sh`, `update-config.sh`
- `bootstrap/` — first-boot templates rendered by `flash.sh`: `user-data.tpl`, `homewifi.nmconnection.tpl`

## Setup

1. Create `.env.local`, see [Secrets](#secrets-never-committed).
2. Router: make sure it hands out its own IP as DNS server, not `PI_IP`. Otherwise the Pi asks itself for DNS before Pi-hole is installed, and the first boot fails.
3. Flash the SD card:
   ```bash
   ./scripts/flash.sh [path/to/base-image.img]
   ```
   Without an argument, picks an image from the latest [raspberrypi-base-image](https://github.com/christianwaldmann/raspberrypi-base-image) release via fzf and caches it in `~/.cache/raspberrypi-home`.
4. Boot the Pi and wait a few minutes. It clones this repo to `/app` and runs `config/setup.sh`.
5. Router: always assign the Pi the same IPv4 address (`PI_IP`). Reboot the Pi if it currently has a different one.
6. Router: hand out `PI_IP` as DNS server via DHCP, and don't announce any DNS server via IPv6 (DHCPv6, Router Advertisement). Then reconnect your computer to the network.
7. Gitea: open `http://gitea.internal` and create the admin account on the install page (under "Administrator Account Settings").
8. Pi-hole: open `http://pihole.internal/admin` and add `true,<subnet>,<router-ip>,<router-domain>` (e.g. `true,192.168.178.0/24,192.168.178.1,fritz.box`) under Settings → DNS (Expert) → Conditional forwarding. Otherwise `raspberrypi-home` doesn't resolve.

## Update config on the Pi

```bash
./scripts/update-config.sh
```

This SSHes into the Pi and runs `config/update-config.sh` in `/app/config` (git pull + `docker compose up -d`).

When a new secret was added, first add it to `/app/config/.env` on the Pi (it is only written at flash time).

## Pi-hole

Web UI: `http://pihole.internal/admin`, login with `PIHOLE_PASSWORD`.

## Gitea

Web UI: `http://gitea.internal`. Registration is disabled. SSH clone URLs use port 2222.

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

The storagebox SSH key is read from `~/.ssh/storagebox` (override with `STORAGEBOX_KEY_PATH`). `SSH_PUBLIC_KEY_PATH` is optional and defaults to `~/.ssh/id_rsa.pub`.
