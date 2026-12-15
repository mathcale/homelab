# Runs as root on the target, after deploy.sh defines HOST and CONFIG_B64.
set -euo pipefail

ALLOY_VERSION=1.22.1

if ! dpkg-query -W -f='${Version}' alloy 2>/dev/null | grep -q "^${ALLOY_VERSION}"; then
  export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l NEEDRESTART_SUSPEND=1
  if [ ! -s /etc/apt/keyrings/grafana.gpg ]; then
    apt-get update -qq
    apt-get install -y -qq ca-certificates curl gpg >/dev/null
    mkdir -p /etc/apt/keyrings
    curl -fsSL https://apt.grafana.com/gpg.key | gpg --dearmor --yes -o /etc/apt/keyrings/grafana.gpg
    echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" >/etc/apt/sources.list.d/grafana.list
  fi
  apt-get update -qq
  apt-get install -y -qq --allow-downgrades "alloy=${ALLOY_VERSION}*" >/dev/null
  apt-mark hold alloy >/dev/null
fi

for group in adm systemd-journal docker; do
  getent group "$group" >/dev/null && usermod -aG "$group" alloy
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "$CONFIG_B64" | base64 -d | tar -xz -C "$tmp"

[ -f "$tmp/hosts/$HOST/setup.sh" ] && bash "$tmp/hosts/$HOST/setup.sh"

staged="$tmp/etc"
mkdir -p "$staged"
cp "$tmp"/common/*.alloy "$staged/"
[ -S /var/run/docker.sock ] && cp "$tmp"/docker/*.alloy "$staged/"
compgen -G "$tmp/hosts/$HOST/*.alloy" >/dev/null && cp "$tmp"/hosts/"$HOST"/*.alloy "$staged/"

alloy validate "$staged" >/dev/null

rm -f /etc/alloy/*.alloy
install -m 0644 -o root -g alloy "$staged"/*.alloy /etc/alloy/

cat >/etc/default/alloy <<'EOF'
CONFIG_FILE="/etc/alloy"
CUSTOM_ARGS="--disable-reporting --server.http.listen-addr=127.0.0.1:12345"
RESTART_ON_UPGRADE=true
EOF

chown -R alloy:alloy /var/lib/alloy
systemctl enable -q alloy
systemctl restart alloy
sleep 5
systemctl is-active --quiet alloy
echo "alloy $(alloy --version | head -1 | awk '{print $3}') on $HOST: $(ls /etc/alloy | tr '\n' ' ')"
