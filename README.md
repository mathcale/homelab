# Homelab

Everything related to my Homelab and virtualized environments, including container configurations, VM templates and more.

I'm still figuring out how to make here pretty enough, so consider this repo a **WIP** for now.

## Inventory

Proxmox VE 9.2 on `pve.home.lan`.

| ID  | Type | Host     | IP           | Managed by                         | Services                                                                                       |
| --- | ---- | -------- | ------------ | ---------------------------------- | ---------------------------------------------------------------------------------------------- |
| 100 | VM   | proxy    | 192.168.1.51 | compose (`~/homelab`)              | nginx-proxy-manager, watchtower                                                                |
| 101 | LXC  | homepage | 192.168.1.52 | systemd (`/opt/homepage`)          | homepage (config in `homepage/config`)                                                         |
| 102 | VM   | template | -            | -                                  | stopped, base template                                                                         |
| 103 | VM   | vault    | 192.168.1.53 | systemd                            | NFS server, see [`vault/`](vault/)                                                                                |
| 104 | VM   | crafty   | 192.168.1.54 | compose (`~/homelab`)              | crafty-controller, docker-socket-proxy, watchtower                                             |
| 105 | VM   | servarr  | 192.168.1.55 | Portainer stacks                   | arr (qbittorrent, nzbget, prowlarr, sonarr, radarr, bazarr, deunhealth), metube, navidrome, watchtower, apple-music-downloader* |
| 106 | VM   | docker   | 192.168.1.56 | Portainer stacks, compose (`~/homelab`) | [`monitoring/`](monitoring/) (prometheus, loki, grafana, postgres, exporters), influxdb-v2, speedtest-tracker, overlook, watchtower |
| 107 | LXC  | jellyfin | 192.168.1.57 | systemd                            | jellyfin                                                                                       |
| 110 | LXC  | uptimekuma | 192.168.1.59 | systemd (community script)         | uptime-kuma (monitors in [`uptime-kuma/`](uptime-kuma/))                                       |

\* not tracked in this repo.

Not currently deployed: `influxdb-v1`, `homepage/docker-compose.yml` (homepage runs natively in its LXC).

## Monitoring

Every VM, LXC and the Proxmox node runs [Grafana Alloy](alloy/), shipping host metrics, container metrics (via [`cadvisor/`](cadvisor/) on Docker hosts) and logs to the stack in [`monitoring/`](monitoring/) on the `docker` VM. Proxmox's external metric server writes to InfluxDB. Grafana is at `https://grafana.calegaro.net`, with dashboards and alert rules provisioned from `monitoring/grafana/provisioning/`.

| Signal | Collector | Store |
| --- | --- | --- |
| Host, container, app metrics | Alloy, cAdvisor, [`arr-exporters/`](arr-exporters/) | Prometheus |
| Proxmox node and guest stats | Proxmox external metric server | InfluxDB |
| Journal, Docker, OPNsense syslog, NPM logs | Alloy | Loki |
| Grafana state | - | PostgreSQL |

Deploy the agent with `alloy/deploy.sh <host>...`, and the stack with `docker compose up -d` in `~/homelab/monitoring` on the `docker` VM after syncing `monitoring/` (secrets live only in `monitoring/secrets/` there).

## Setup new VM

```sh
bash <(curl -s https://raw.githubusercontent.com/mathcale/homelab/refs/heads/main/scripts/setup-vm.sh)
```
