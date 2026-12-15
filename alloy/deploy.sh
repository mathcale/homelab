#!/usr/bin/env bash
# Usage: alloy/deploy.sh <host>...
# Installs Grafana Alloy on Proxmox guests (by name) or the node itself ("pve"),
# with common/*.alloy, docker/*.alloy where Docker runs, and hosts/<host>/*.alloy;
# hosts/<host>/setup.sh, if present, runs as root first.
set -euo pipefail
cd "$(dirname "$0")"

PVE=root@pve.home.lan
SSH=(ssh -o BatchMode=yes)

as_root() {
  local host=$1 id
  if [ "$host" = pve ]; then
    "${SSH[@]}" "$PVE" bash -s
    return
  fi
  id=$("${SSH[@]}" -n "$PVE" pct list | awk -v h="$host" 'NR>1 && $NF==h {print $1}')
  if [ -n "$id" ]; then
    "${SSH[@]}" "$PVE" "pct exec $id -- bash -s"
    return
  fi
  id=$("${SSH[@]}" -n "$PVE" qm list | awk -v h="$host" 'NR>1 && $2==h {print $1}')
  [ -n "$id" ] || { echo "unknown host: $host" >&2; return 1; }
  "${SSH[@]}" "$PVE" "qm guest exec $id --pass-stdin 1 --timeout 600 -- bash -s" |
    python3 -c 'import json,sys; r=json.load(sys.stdin); sys.stdout.write(r.get("out-data","")); sys.stderr.write(r.get("err-data","")); sys.exit(r.get("exitcode",1))'
}

for host in "$@"; do
  {
    printf 'HOST=%q\nCONFIG_B64=%q\n' "$host" "$(tar -cz common docker $(ls -d "hosts/$host" 2>/dev/null) | base64 -w0)"
    cat install.sh
  } | as_root "$host"
done
