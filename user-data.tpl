#cloud-config

users:
  - name: pi
    groups: [docker, sudo, adm]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
      - "${SSH_PUBKEY}"

ssh_pwauth: false

network:
  version: 2
  wifis:
    wlan0:
      access-points:
        "${WIFI_SSID}":
          password: "${WIFI_PASSWORD}"
      dhcp4: true
      regulatory-domain: DE

runcmd:
  - timedatectl set-ntp true
  - nmcli radio wifi on || true
  - rfkill unblock wifi || true
  - i=0; until curl -ksI --max-time 5 https://github.com >/dev/null 2>&1; do sleep 2; i=$((i+1)); [ "$i" -ge 30 ] && break; done
  - date -s "$(curl -ksI --max-time 10 https://github.com | grep -i '^date:' | cut -d' ' -f2-)" || true
  - git clone https://github.com/christianwaldmann/raspberrypi-home.git /app
  - chmod 0755 /app/setup.sh
  - /app/setup.sh
