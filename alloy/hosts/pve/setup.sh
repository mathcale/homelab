set -euo pipefail

VERSION=0.14.0
SHA256=875983cd27affc5a682401930e5a8eea3f06c325fe6d6a7228c5547d882685b3

if ! /usr/local/bin/smartctl_exporter --version 2>&1 | grep -q "version $VERSION"; then
  dl=$(mktemp -d)
  curl -fsSL -o "$dl/se.tgz" "https://github.com/prometheus-community/smartctl_exporter/releases/download/v$VERSION/smartctl_exporter-$VERSION.linux-amd64.tar.gz"
  echo "$SHA256  $dl/se.tgz" | sha256sum -c --quiet
  tar -xzf "$dl/se.tgz" -C "$dl" --strip-components=1
  install -m 0755 "$dl/smartctl_exporter" /usr/local/bin/smartctl_exporter
  rm -rf "$dl"
fi

cat >/etc/systemd/system/smartctl_exporter.service <<'UNIT'
[Unit]
Description=smartctl exporter
After=network-online.target

[Service]
ExecStart=/usr/local/bin/smartctl_exporter --web.listen-address=127.0.0.1:9633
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
systemctl enable -q smartctl_exporter
systemctl restart smartctl_exporter
