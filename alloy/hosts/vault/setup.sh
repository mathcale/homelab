set -euo pipefail

cat >/etc/systemd/system/smartctl_exporter.service <<'UNIT'
[Unit]
Description=smartctl exporter
After=network-online.target

[Service]
ExecStart=/usr/bin/smartctl_exporter --web.listen-address=127.0.0.1:9633
Restart=on-failure
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
CapabilityBoundingSet=CAP_SYS_RAWIO CAP_SYS_ADMIN

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload

if ! dpkg-query -W -f='${Status}' prometheus-smartctl-exporter 2>/dev/null | grep -q 'ok installed'; then
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get install -y -qq prometheus-smartctl-exporter >/dev/null
fi

systemctl enable -q smartctl_exporter
systemctl restart smartctl_exporter
