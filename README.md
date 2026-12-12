# MiniLab

A raw, private-by-default homelab base for a Raspberry Pi 4 B. Everything runs in Docker Compose, everything is reached through WireGuard, and a Discord bot keeps an eye on it.

## What this is

- **A base, not a turnkey product.** It's built around my own hardware and habits. Read it, take what's useful, adapt the rest. Some values are specific to my setup (see [Adapting it](#adapting-it)).
- **Sized for a Raspberry Pi 4 B (8 GB).** The OS runs from the SD card, all data lives on a USB SSD mounted at `/mnt/ssd`. Images were chosen for arm64.
- **Private by design.** One UDP port is open to the internet: WireGuard. Web apps, game servers, DNS and admin access all go through the tunnel. There is one deliberate exception, [described below](#the-one-exception-pingvin-share).
- **Monitored from Discord.** [minilab-helper](#minilab-helper-the-discord-bot) reports crashes, VPN connections and backups by DM, and lets me start or stop services from my phone.
- **One piece of a bigger whole.** MiniLab belongs to MiniHub, my personal set of small machines: a 3D-printer server (MiniCraft, running MainsailOS), soon a network gateway (MiniGate, see the [Roadmap](#roadmap)), and more over time. MiniLab is the one that hosts services, and the bot already watches MiniCraft too.

The project is maintained. Questions are welcome in [GitHub issues](https://github.com/TitaniumTygerr/minilab/issues).

## Why

MiniLab started in 2023 as a Minecraft server on a Raspberry Pi, for friends. Then the Pi spent three years in a drawer, until a broken leg gave me a lot of free time and a reason to dust it off.

This time I wanted to do it properly. It started with a Valheim server and one question: how do I keep it off the open internet without locking my friends out? A VPN came first, then a Discord bot to tell me when something broke, and the rest grew from there.

I self-host because I like understanding how the pieces fit together, and knowing where my data lives.

## Network architecture

```mermaid
flowchart TB
    peers["VPN peers<br/>admins and guests"]
    visitor["Anyone with a<br/>Pingvin share link"]
    cf["Cloudflare<br/>quick tunnel"]
    discord["Discord"]
    github["GitHub"]
    router["Home router<br/>forwards 51820/udp only"]
    lan["Home LAN<br/>MiniCraft, …"]

    subgraph pi["Raspberry Pi 4 B · UFW denies everything but 51820/udp"]
        subgraph wgns["WireGuard network namespace"]
            wg["WireGuard<br/>10.13.13.1 · firewall.sh"]
            swag["SWAG<br/>reverse proxy, wildcard TLS"]
            games["Game servers<br/>Valheim · Cobblemon · Zomboid"]
        end
        subgraph bridge["minilab bridge network · 172.20.0.0/24"]
            pihole["Pi-hole<br/>DNS + local records"]
            apps["Web apps<br/>Nextcloud · Vaultwarden · Jellyfin<br/>Gitea · Scoreboard"]
            mariadb["MariaDB"]
            pingvin["Pingvin Share"]
            cloudflared["cloudflared"]
            bot["minilab-helper<br/>Discord bot"]
            kuma["Uptime Kuma"]
            dockge["Dockge"]
            runner["GitHub Actions runner"]
        end
        subgraph proxynet["docker-proxy network · internal"]
            dsp["docker-socket-proxy"]
        end
        host["Host<br/>SSH · Docker engine"]
    end

    peers -- "WireGuard · 51820/udp" --> router --> wg
    wg --> swag --> apps
    swag --> kuma
    swag -. "admins only" .-> dockge
    wg --> games
    wg -- "DNS" --> pihole
    wg -. "admins only" .-> mariadb
    wg -. "admins only" .-> host
    wg -. "admins only" .-> lan
    apps --> mariadb
    visitor --> cf -- "outbound tunnel" --> cloudflared --> pingvin
    bot -- "filtered Docker API" --> dsp --> host
    kuma -- "read-only Docker API" --> dsp
    dockge -- "raw Docker socket" --> host
    bot --> discord
    runner -- "polls for jobs" --> github
    runner -. "deploy requests<br/>no Docker access" .-> host
    bot -- "printer status" --> lan
```

### What's exposed

- The router forwards a single port, `51820/udp`, to WireGuard. UFW on the host denies everything else. SSH only accepts connections from the LAN and the VPN.
- SWAG and the game servers share WireGuard's network namespace (`network_mode: service:wireguard`), so peers reach them directly on the tunnel address. No container publishes a port on the host except WireGuard: from outside the Pi, the tunnel is the only way in.
- Peers use a full tunnel (`AllowedIPs = 0.0.0.0/0`): all their traffic goes through the Pi, so Pi-hole blocks ads on their devices wherever they are.

### How names resolve

Every web app has a real domain, `<app>.<subdomain>.duckdns.org`, with a valid wildcard TLS certificate. SWAG gets the certificate through a DNS challenge with DuckDNS, so no HTTP port ever has to be opened.

Publicly, those names point at the home IP, where nothing answers but WireGuard. Inside the tunnel, Pi-hole local records point them at the Pi. The result: the names only work for VPN peers, and everyone gets proper HTTPS without self-signed certificates.

### Admins and guests

WireGuard peers come in two kinds. [services/wireguard/firewall.sh](services/wireguard/firewall.sh) applies the rules when the tunnel comes up, and the admin peers are listed in `.env` (`WG_ADMIN_PEERS`).

| Access | Guests | Admins |
|---|:-:|:-:|
| Web apps through SWAG | ✅ | ✅ |
| Game servers | ✅ | ✅ |
| Pi-hole DNS and internet through the tunnel | ✅ | ✅ |
| Gitea over SSH (port 2222) | ✅ | ✅ |
| Pi-hole admin UI, Vaultwarden admin page, Dockge | ❌ | ✅ |
| Host SSH, MariaDB | ❌ | ✅ |
| Home LAN (MiniCraft, …) | ❌ | ✅ |

Guests still need an account in each app: sign-ups are disabled in Nextcloud, Vaultwarden and Gitea.

### The one exception: Pingvin Share

Pingvin Share is a file-sharing app, and its point is to send files to people who don't have the VPN. So it's published through a Cloudflare quick tunnel: `cloudflared` opens an outbound connection to Cloudflare, which serves Pingvin on a random `trycloudflare.com` URL. No port is opened, and the URL changes every time the tunnel restarts. [services/pingvin/entrypoint.sh](services/pingvin/entrypoint.sh) picks up the new URL at startup so share links stay correct.

The tunnel only reaches a filtered port: [services/pingvin/Caddyfile.public](services/pingvin/Caddyfile.public) lets visitors open and download shares, nothing else. Signing up, signing in, uploading and the admin pages only work over the VPN.

## Services

Each compose file holds one category of services. Some categories are always on, the others are [Compose profiles](https://docs.docker.com/compose/how-tos/profiles/) that I start on demand, mostly to save RAM.

| Category | File | Runs | Services |
|---|---|---|---|
| Network | [compose/network.yml](compose/network.yml) | always | WireGuard, Pi-hole, SWAG, DuckDNS (dynamic DNS), cloudflared |
| Utils | [compose/utils.yml](compose/utils.yml) | always | docker-socket-proxy, backup, monthly reboot |
| Interface | [compose/interface.yml](compose/interface.yml) | always | minilab-helper (Discord bot), Uptime Kuma (uptime checks), Dockge (stack manager) |
| Web apps | [compose/web-apps.yml](compose/web-apps.yml) | always | Nextcloud (files), Vaultwarden (passwords), Pingvin Share (file sharing) |
| Apps | [compose/apps.yml](compose/apps.yml) | on demand | Jellyfin (media), CRG roller derby scoreboard, Gitea |
| Game servers | [compose/game-servers.yml](compose/game-servers.yml) | on demand | Valheim, Cobblemon (Minecraft modpack), Project Zomboid |
| Dev tools | [compose/dev-tools.yml](compose/dev-tools.yml) | always | MariaDB, GitHub Actions runner (deploys) |

[docker-compose.yml](docker-compose.yml) defines the two networks and includes every file. `docker compose up -d` starts the always-on services. On-demand ones start from Discord with `/start`, or with `docker compose --profile <profile> up -d <service>`.

The compose files only describe how each service runs. Its environment and its Docker labels sit in their own files, in one folder per category, named after the compose file:

- [compose/environments/](compose/environments/): `<category>/<service>.env`, loaded with `env_file`. Secrets stay in `.env` and are referenced as `${VAR}`. [common.env](compose/environments/common.env) holds what every service shares (the time zone). A service that needs nothing else has no file of its own.
- [compose/definition-labels/](compose/definition-labels/): `<category>/<service>.labels`, loaded with `label_file`. The `minilab.*` labels tell the monitoring which containers to follow, how to show them, and which ones can be started and stopped remotely. The `socket-proxy.allow.*` labels say which Docker API calls a container may make (see below).

`label_file` needs Docker Compose 2.32 or later.

## minilab-helper, the Discord bot

The bot lives in [services/minilab-helper-v2/](services/minilab-helper-v2/). It's written in [Gleam](https://gleam.run) and runs on the Erlang VM. It only answers its owner (`DISCORD_OWNER_ID`), and its messages are in French.

| Command | What it does |
|---|---|
| `/overview` | Services, resources and VPN in one message |
| `/status` | State and health of every service, by category |
| `/resources` | CPU, RAM, temperature, SD and SSD usage of the Pi |
| `/start`, `/stop`, `/restart` | Control the on-demand services (games, apps, Gitea) |
| `/vpn` | Connected WireGuard peers |
| `/minicraft` | State of the 3D-printer server: Klipper, Mainsail, webcam, CPU and storage |

![/overview in Discord: Pi temperature, CPU, RAM and disk usage, then services grouped by category with their health and resource usage](docs/images/bot-overview.png)

It also sends DMs on its own:

- when a service stops, changes health, or keeps restarting;
- when a VPN peer connects or disconnects;
- with a summary after each nightly backup.

![Bot DMs: a service started from Discord, Valheim exiting, the scoreboard back to running and healthy](docs/images/bot-alerts.png)

![Nightly maintenance report: last reboot, backup time, and a check mark for each service that got a new archive; unchanged ones were skipped](docs/images/bot-backup-report.png)

It talks to Docker only through `docker-socket-proxy` ([wollomatic/socket-proxy](https://github.com/wollomatic/socket-proxy)), on an internal network. The proxy denies everything by default. Each client gets its own allowlist of method and path regexes, set by `socket-proxy.allow.get` and `socket-proxy.allow.post` labels in its labels file. The bot may read a container's state and stats, start, stop and restart containers, and run commands only in `wireguard` (for `wg show`). It can't create, delete or build anything. The proxy runs without root, on a read-only filesystem, with no capabilities, and needs `DOCKER_GID` in `.env`. Blocked calls show up in its logs with the reason.

Host metrics come from read-only mounts of `/proc`, `/sys` and the disks.

The bot has unit tests (`gleam test` in `services/minilab-helper-v2/`). The Docker build runs them, so a failing test means no new image.

## Uptime Kuma and Dockge

[Uptime Kuma](https://github.com/louislam/uptime-kuma) checks that each service answers and keeps its uptime history. Its data lives in MariaDB, so the nightly dump covers it. Its Docker monitors go through `docker-socket-proxy` (Docker host `http://docker-socket-proxy:2375` in its settings), which only lets it list containers and read their state. SWAG serves it with its bundled conf: every peer can reach it, the dashboard needs an account, and status pages can be shown to guests.

[Dockge](https://github.com/louislam/dockge) manages Compose stacks from the browser. It only manages its own, in `/mnt/ssd/dockge/stacks`: the minilab stack stays in this repo, run by `minilab.service`. Dockge creates containers, so it gets the raw Docker socket, which makes it root on the Pi. That's why SWAG only lets admin peers reach it ([services/swag/dockge.subdomain.conf](services/swag/dockge.subdomain.conf)), on top of its own login.

## Automation

- **Ordered startup.** [scripts/setup-boot.sh](scripts/setup-boot.sh) installs a `minilab.service` systemd unit. On boot it runs `docker compose up -d`, which respects `depends_on` and healthchecks. Without it, Docker would restart containers in random order, and a service inside WireGuard's namespace could start before WireGuard and stay broken.
- **Updates on every boot.** Once the stack is up, [scripts/boot-update.sh](scripts/boot-update.sh) pulls every image, rebuilds the local ones, recreates the containers, and leaves on-demand services stopped but up to date.
- **`:latest` on purpose.** Images track `:latest`, or the closest tag that moves with new releases. I'd rather roll back now and then after a bad release, or be pushed to adapt the project, than put off migrations forever.
- **Deploys on push.** A service built from its own repo (MinisButler, soon) is redeployed on every push to its `main`. The GitHub Actions runner has no access to Docker: its workflow only writes the commit hash in `/mnt/ssd/deploy/requests/<service>`. On the host, a systemd unit installed by [scripts/setup-deploy.sh](scripts/setup-deploy.sh) sees it, and [scripts/deploy.sh](scripts/deploy.sh) fetches that commit in the host's own clone of the repo, rebuilds the image and recreates that one service. The workflow then reads the result and the build log in `/mnt/ssd/deploy/results`, mounted read-only. The deploy script runs as root, so it accepts nothing from the runner but a hash, and only for a commit on `main`.
- **Nightly backups at 4:00.** The [backup](services/backup/backup.sh) container archives each service's data and dumps MariaDB. It skips archives identical to the previous one and keeps the last 5 per service (1 for Nextcloud data). Backups go to `/mnt/ssd/backups`.
- **Monthly reboot.** On the 1st at 4:00, the [reboot](services/reboot/reboot.sh) container waits for that night's backup, then reboots the Pi through the host's D-Bus. The boot then applies updates.

## Getting started

### Requirements

- A Raspberry Pi 4 B. 8 GB is recommended: Cobblemon alone is allowed up to 5 GB.
- A USB SSD for data, and an SD card for the OS.
- A 64-bit Linux distribution with systemd. `setup-rpi.sh` assumes a Debian-based one (apt, UFW): I run Ubuntu Server, and Raspberry Pi OS Lite should work just as well, since the scripts were first written for it.
- A public IPv4 address and a router that can forward a UDP port.
- A [DuckDNS](https://www.duckdns.org) subdomain and a [Discord bot application](https://discord.com/developers/applications).

### Install

Run these on the Pi, from the repo:

1. `sudo ./scripts/setup-rpi.sh`: system updates, Docker, UFW, fail2ban, unattended upgrades.
2. `sudo ./scripts/setup-ssd.sh`: formats the SSD, mounts it on `/mnt/ssd` and creates the folders. **It wipes the disk**: check `DEVICE` at the top of the script first.
3. `sudo ./scripts/setup-media.sh`: creates a size-capped volume for media, shared by Nextcloud and Jellyfin.
4. `cp .env.example .env` and fill it in.
5. `docker compose up -d mariadb`, then `./scripts/setup-databases.sh` to create the app databases.
6. `sudo ./scripts/setup-boot.sh`: installs `minilab.service` and starts the stack.
7. For each service deployed from its own repo: `sudo ./scripts/setup-deploy.sh <service> <git-url>`, before adding the service to compose. The runner registers on the repo set in `GITHUB_RUNNER_REPO_URL`.

Then, outside the repo:

- Forward `51820/udp` on the router to the Pi.
- Make WireGuard's `PostUp` and `PostDown` call `sh /minilab/firewall.sh up %i` and `sh /minilab/firewall.sh down %i`, in both `/mnt/ssd/wireguard/config/templates/server.conf` (used whenever the image regenerates the config, for example when `WG_PEERS` changes) and `/mnt/ssd/wireguard/config/wg_confs/wg0.conf` (used at each start). Then run `docker exec wireguard sh /minilab/firewall.sh up wg0`: restarting `wireguard` would cut off the containers that share its network. Until these rules are in place, `wireguard` stays unhealthy.
- Create `/mnt/ssd/swag/config/nginx/admin-peers.conf` with one `allow <admin peer IP>;` line per admin peer.
- Enable SWAG's bundled proxy confs for the apps that don't have one in [services/swag/](services/swag/): in `/mnt/ssd/swag/config/nginx/proxy-confs/`, copy `<app>.subdomain.conf.sample` to `<app>.subdomain.conf` for `nextcloud`, `jellyfin`, `gitea`, `pingvin-share` and `uptime-kuma`, then restart `swag`.
- Add Pi-hole local DNS records for your app domains.
- Open Uptime Kuma and Dockge as soon as they're up and create their admin account: until then, the first visitor gets it.
- Hand out peer configs: WireGuard generates them in `/mnt/ssd/wireguard/config/peer_<name>/`, QR code included.

### Adapting it

Values that are specific to my setup and worth checking:

- Time zone `Europe/Paris` in every service.
- Fixed container IPs in `172.20.0.0/24`, also used by `firewall.sh`.
- `/dev/sda` in `setup-ssd.sh`, the 40 GB media cap in `setup-media.sh`, uid/gid `1000`.
- `MINILAB_USER` in `setup-rpi.sh` (default `minilab`): any user works, the script adds it to the `docker` group.
- arm64-specific images for Valheim and Project Zomboid, and Cobblemon's memory limits.
- The bot's service list is hardcoded in [docker_services.gleam](services/minilab-helper-v2/src/minilab_helper/dictionaries/docker_services.gleam). A new service needs an entry there to show up.
- A new web app needs a SWAG proxy conf. If SWAG ships one that works as-is, enable it on the SSD. If it needs changes or doesn't exist, write it in [services/swag/](services/swag/) and mount it in the compose file. Either way, add its name to Pi-hole.
- The MiniCraft host (`mini.craft`) is hardcoded in [minicraft.gleam](services/minilab-helper-v2/src/minilab_helper/minicraft.gleam).

The rule I follow: logic lives in the repo, personal values live in `.env` or on the SSD.

## Known limitations

- **Backups live on the same SSD as the data.** They protect against mistakes and bad updates, not against a dead disk. There's no off-machine copy yet.
- **After a power cut,** Docker restarts the containers that were running in random order, before `minilab.service` can start things properly. The `up -d` that follows repairs what failed.
- **Valheim is an x86 server running under emulation,** and steamcmd updates are unreliable there.

## Roadmap

**Short term**
- Replace minilab-helper with **MinisButler**: a single app that runs the Discord bot and a web dashboard, keeps 30 days of metrics, and is redeployed on every push.

**Medium term**
- Open MinisButler to VPN guests, limited to what concerns them: DMs about their own VPN connections, commands to see which apps and games are up.

**Long term**
- **MiniLab v2** moves the services to a Raspberry Pi 5 or an x86 equivalent, with more power and much more storage.
- The current Pi 4 becomes **MiniGate**: it keeps only the network layer (VPN, DNS, reverse proxy) and routes traffic to the services on MiniLab v2.

## Questions

Open a [GitHub issue](https://github.com/TitaniumTygerr/minilab/issues), whether it's about a design choice or adapting the setup to your own hardware.
