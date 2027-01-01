# MiniLab

A raw, private-by-default homelab base for a small x86 PC, a Lenovo ThinkCentre M720q Tiny. Everything runs in Docker Compose, everything is reached through [MiniGate](https://github.com/TitaniumTygerr/minigate)'s WireGuard, and MinisButler keeps an eye on it from Discord and a web dashboard.

## What this is

- **A base, not a turnkey product.** It's built around my own hardware and habits. Read it, take what's useful, adapt the rest. Some values are specific to my setup (see [Adapting it](#adapting-it)).
- **Sized for a ThinkCentre M720q Tiny** (Intel Core i5-8500T, 16 GB). The OS runs from its own disk, all data lives on an SSD mounted at `/mnt/ssd`. Images are x86-64, and Jellyfin transcodes on the CPU's integrated GPU (Intel Quick Sync).
- **Private by design.** No router port leads to MiniLab. Its services publish their ports on the home LAN, and from the internet the only way in is MiniGate: WireGuard for web apps and game servers, plus one deliberate exception for [Pingvin Share](#the-one-exception-pingvin-share).
- **Monitored from Discord and a dashboard.** [MinisButler](https://github.com/TitaniumTygerr/minisbutler) reports crashes and backups by DM, keeps 30 days of metrics, and lets me start or stop services from my phone or a browser.
- **One piece of a bigger whole.** MiniLab belongs to MiniHub, my personal set of small machines: a network gateway (MiniGate, a Raspberry Pi 4 B), a 3D-printer server (MiniCraft, running MainsailOS), and more over time. MiniLab is the one that hosts services, and MinisButler watches MiniGate and MiniCraft too.

The project is maintained. Questions are welcome in [GitHub issues](https://github.com/TitaniumTygerr/minilab/issues).

## Why

MiniLab started in 2023 as a Minecraft server on a Raspberry Pi, for friends. Then the Pi spent three years in a drawer, until a broken leg gave me a lot of free time and a reason to dust it off.

This time I wanted to do it properly. It started with a Valheim server and one question: how do I keep it off the open internet without locking my friends out? A VPN came first, then a Discord bot to tell me when something broke, and the rest grew from there. The Pi ended up running out of power and storage, so the services moved to a ThinkCentre, and the Pi kept the network layer as MiniGate.

I self-host because I like understanding how the pieces fit together, and knowing where my data lives.

## How it's reached

```mermaid
flowchart LR
    peers["VPN peers"]
    visitor["Anyone with a<br/>Pingvin share link"]
    lan["Home LAN"]
    discord["Discord"]
    github["GitHub"]

    subgraph gate["MiniGate"]
        wg["WireGuard + SWAG"]
        cloudflared["cloudflared"]
    end

    subgraph lab["MiniLab · ports published on the LAN"]
        apps["Web apps · MinisButler"]
        games["Game servers · Gitea SSH"]
        pingvin["Pingvin Share<br/>public port"]
        mariadb["MariaDB"]
        runner["GitHub Actions runner"]
    end

    minicraft["MiniCraft"]

    peers --> wg
    wg -- "HTTPS, proxied" --> apps
    wg -- "forwarded" --> games
    visitor --> cloudflared --> pingvin
    lan --> lab
    apps --> mariadb
    apps -- "MinisButler, relayed by MiniGate" --> wg --> minicraft
    apps --> discord
    runner -- "polls for jobs" --> github
```

MiniGate holds the whole network layer: WireGuard, Pi-hole, the SWAG reverse proxy with its wildcard certificate, DuckDNS and the Cloudflare tunnel. Its [README](https://github.com/TitaniumTygerr/minigate) explains the tunnel, the admin and guest peers, and how names resolve. MiniLab only publishes ports on the LAN, for MiniGate and for devices at home:

| Service | LAN port | Used by MiniGate for |
|---|---|---|
| Nextcloud | 8443 (HTTPS, self-signed) | SWAG |
| Vaultwarden | 8080 | SWAG |
| Pingvin Share | 3000, and 3001 for the public part | SWAG, and cloudflared on 3001 |
| Jellyfin | 8096 | SWAG |
| Gitea | 3030, and 2222 for SSH | SWAG, and forwarding 2222 to peers |
| CRG scoreboard | 8000 | SWAG |
| MinisButler | 9000 | SWAG |
| MariaDB | 3306 | nothing (admins reach it over the LAN) |
| Cobblemon | 25565/tcp | forwarding to peers |
| Valheim | 2456-2458/udp | forwarding to peers |
| Project Zomboid | 16261-16262/udp | forwarding to peers |
| Core Keeper | 27015/udp | forwarding to peers |
| Enshrouded | 15637/udp | forwarding to peers |

The router forwards nothing to MiniLab, so these ports never reach the internet. VPN guests can't reach the LAN either: they only get what MiniGate proxies or forwards.

### The one exception: Pingvin Share

Pingvin Share is a file-sharing app, and its point is to send files to people who don't have the VPN. So MiniGate publishes it through a Cloudflare quick tunnel: `cloudflared` opens an outbound connection to Cloudflare, which serves Pingvin on a random `trycloudflare.com` URL. No port is opened on the router.

The URL changes every time the tunnel restarts. [services/pingvin/entrypoint.sh](services/pingvin/entrypoint.sh) reads it from MiniGate at startup, then checks it every minute. When it changes, the container exits and Docker starts it again with the new URL, so share links stay correct.

The tunnel only reaches port 3001, which [services/pingvin/Caddyfile.public](services/pingvin/Caddyfile.public) filters: visitors can open and download shares, nothing else. Signing up, signing in, uploading and the admin pages only work over the VPN.

## Services

Each compose file holds one category of services. Some categories are always on, the others are [Compose profiles](https://docs.docker.com/compose/how-tos/profiles/) that I start on demand, mostly to save RAM.

| Category | File | Runs | Services |
|---|---|---|---|
| Utils | [compose/utils.yml](compose/utils.yml) | always | docker-socket-proxy, backup, monthly reboot |
| Interface | [compose/interface.yml](compose/interface.yml) | always | MinisButler (Discord bot and web dashboard) |
| Web apps | [compose/web-apps.yml](compose/web-apps.yml) | always | Nextcloud (files), Vaultwarden (passwords), Pingvin Share (file sharing) |
| Apps | [compose/apps.yml](compose/apps.yml) | on demand | Jellyfin (media), CRG roller derby scoreboard, Gitea |
| Game servers | [compose/game-servers.yml](compose/game-servers.yml) | on demand | Valheim, Cobblemon (Minecraft modpack), Project Zomboid, Core Keeper, Enshrouded |
| Dev tools | [compose/dev-tools.yml](compose/dev-tools.yml) | always | MariaDB, GitHub Actions runner (deploys) |

[docker-compose.yml](docker-compose.yml) defines the two networks and includes every file. `docker compose up -d` starts the always-on services. On-demand ones start from Discord with `/start`, or with `docker compose --profile <profile> up -d <service>`.

The compose files only describe how each service runs. Its environment and its Docker labels sit in their own files, in one folder per category, named after the compose file:

- [compose/environments/](compose/environments/): `<category>/<service>.env`, loaded with `env_file`. Secrets stay in `.env` and are referenced as `${VAR}`. [common.env](compose/environments/common.env) holds what every service shares (the time zone). A service that needs nothing else has no file of its own.
- [compose/definition-labels/](compose/definition-labels/): `<category>/<service>.labels`, loaded with `label_file`. The `minilab.*` labels tell the monitoring which containers to follow, how to show them, and which ones can be started and stopped remotely. The `socket-proxy.allow.*` labels say which Docker API calls a container may make (see below).

`label_file` needs Docker Compose 2.32 or later.

Containers reach Docker only through `docker-socket-proxy` ([wollomatic/socket-proxy](https://github.com/wollomatic/socket-proxy)), on an internal network. The proxy denies everything by default. Each client gets its own allowlist of method and path regexes, set by `socket-proxy.allow.get` and `socket-proxy.allow.post` labels in its labels file. MinisButler, for instance, may read a container's state and stats, and start, stop and restart containers. It can't create, delete, build or run anything. The proxy runs without root, on a read-only filesystem, with no capabilities, and needs `DOCKER_GID` in `.env`. Blocked calls show up in its logs with the reason.

## Automation

- **Ordered startup.** [scripts/setup-boot.sh](scripts/setup-boot.sh) installs a `minilab.service` systemd unit. On boot it runs `docker compose up -d`, which respects `depends_on` and healthchecks. Without it, Docker would restart containers in random order, and an app could start before its database. Docker itself waits for `/mnt/ssd`, so it never starts anything on an empty mount point.
- **Updates on every boot.** Once the stack is up, [scripts/boot-update.sh](scripts/boot-update.sh) pulls every image, rebuilds the local ones, recreates the containers, and leaves on-demand services stopped but up to date.
- **`:latest` on purpose.** Images track `:latest`, or the closest tag that moves with new releases. I'd rather roll back now and then after a bad release, or be pushed to adapt the project, than put off migrations forever.
- **Deploys on push.** A service built from its own repo (MinisButler) is redeployed on every push to its `main`. The GitHub Actions runner has no access to Docker: its workflow only writes the commit hash in `/mnt/ssd/deploy/requests/<service>`. On the host, a systemd unit installed by [scripts/setup-deploy.sh](scripts/setup-deploy.sh) sees it, and [scripts/deploy.sh](scripts/deploy.sh) fetches that commit in the host's own clone of the repo, rebuilds the image and recreates that one service. The workflow then reads the result and the build log in `/mnt/ssd/deploy/results`, mounted read-only. The deploy script runs as root, so it accepts nothing from the runner but a hash, and only for a commit on `main`.
- **Nightly backups at 4:00.** The [backup](services/backup/backup.sh) container archives each service's data and dumps MariaDB. It skips archives identical to the previous one and keeps the last 5 per service (1 for Nextcloud data). Backups go to `/mnt/ssd/backups`.
- **Monthly reboot.** On the 1st at 4:00, the [reboot](services/reboot/reboot.sh) container waits for that night's backup, gives MinisButler 10 min to announce it, then reboots the machine through the host's D-Bus. The boot then applies updates.

## Getting started

### Requirements

- An x86-64 PC, with the data on its own filesystem: a second disk, or a partition left unformatted when installing the OS. Mine is a ThinkCentre M720q Tiny (i5-8500T, 16 GB) with a single 512 GB SATA SSD: 100 GB for Debian, 8 GB of swap, and the rest for data. 16 GB is enough for the always-on services plus a couple of game servers, not all of them at once: Cobblemon alone is allowed up to 5 GB, and Enshrouded runs its Windows server through Proton.
- An Intel CPU with an integrated GPU for Jellyfin's hardware transcoding. Without one, remove `devices` and `group_add` from Jellyfin in [compose/apps.yml](compose/apps.yml).
- Debian or Ubuntu Server, 64-bit. `setup-host.sh` uses apt, UFW and systemd.
- [MiniGate](https://github.com/TitaniumTygerr/minigate), or another gateway that does its job: VPN, DNS and reverse proxy.
- A [DuckDNS](https://www.duckdns.org) subdomain for the app domains, and a [Discord application](https://discord.com/developers/applications) for MinisButler.

### Install

First, in the BIOS (F1 at boot on a ThinkCentre), set *Power → After Power Loss* to *Power On*, so the machine starts again after a power cut. Give it a fixed LAN IP (a DHCP reservation on the router).

Then run these on the machine, from the repo:

1. `sudo ./scripts/setup-host.sh`: system updates, Docker with log rotation, UFW, fail2ban, unattended upgrades, SMART tools.
2. `lsblk`, then `sudo ./scripts/setup-ssd.sh /dev/<data disk or partition>`: formats it, mounts it on `/mnt/ssd` and creates the folders. **It wipes what you give it**, and refuses anything in use, like the system disk.
3. `sudo ./scripts/setup-media.sh`: creates a size-capped volume for media, shared by Nextcloud and Jellyfin.
4. `cp .env.example .env` and fill it in.
5. `docker compose up -d mariadb`, then `./scripts/setup-databases.sh` to create the app databases.
6. `sudo ./scripts/setup-deploy.sh minisbutler https://github.com/TitaniumTygerr/minisbutler.git`: clones MinisButler, which compose builds from, and lets the runner redeploy it. Do the same for any other service deployed from its own repo, before adding it to compose. The runner registers on the repo set in `GITHUB_RUNNER_REPO_URL`.
7. `sudo ./scripts/setup-boot.sh`: installs `minilab.service` and starts the stack.

Then, outside the repo:

- On MiniGate: set `MINILAB_IP` to MiniLab's LAN IP in its `.env`, and point Pi-hole's `mini.lab` record at the same IP. SWAG reaches the apps through that name.
- In Nextcloud's `/mnt/ssd/nextcloud/config/www/nextcloud/config/config.php`, set `trusted_proxies` to MiniGate's LAN IP, and `overwritehost`, `overwriteprotocol` (`https`) and `overwrite.cli.url` to the app's domain.
- In Jellyfin, under *Dashboard → Playback → Transcoding*, choose *Intel QuickSync (QSV)*. Under *Networking*, add MiniGate's LAN IP to the known proxies.
- Set up MinisButler's Discord application, as described in [its README](https://github.com/TitaniumTygerr/minisbutler#2-the-discord-application).

### Adapting it

Values that are specific to my setup and worth checking:

- Time zone `Europe/Paris` in every service.
- The LAN ports: MiniGate's SWAG confs and `firewall.sh` use the same numbers.
- The 40 GB media cap in `setup-media.sh`, uid/gid `1000`.
- `MINILAB_USER` in `setup-host.sh` (default `minilab`): any user works, the script adds it to the `docker` group.
- The Intel iGPU for Jellyfin, and Cobblemon's memory limits.
- MinisButler shows a new service as soon as its container has a `minilab.service` label. Its disks, MiniGate's socket proxy and MiniCraft's relay are set in [minisbutler.env](compose/environments/interface/minisbutler.env), and its dashboard lives on `minisbutler.<subdomain>` (also in MiniGate's SWAG conf). It reads the CPU temperature from the file mounted as `thermal_zone0` in [compose/interface.yml](compose/interface.yml), and zone 0 isn't the CPU on every PC: `grep . /sys/class/thermal/thermal_zone*/type` shows which zone is `x86_pkg_temp`, and that zone's `temp` is the one to mount.
- A new web app publishes a LAN port here, and needs a SWAG proxy conf and a Pi-hole name on MiniGate.

The rule I follow: logic lives in the repo, personal values live in `.env` or on the SSD.

## Known limitations

- **Backups live on the same SSD as the data.** They protect against mistakes and bad updates, not against a dead disk. There's no off-machine copy yet.
- **After a power cut,** Docker restarts the containers that were running in random order, before `minilab.service` can start things properly. The `up -d` that follows repairs what failed.
- **The whole home LAN reaches the published ports,** over plain HTTP for most of them. The router keeps them off the internet, and MiniGate keeps VPN guests away from them, but a device at home is trusted.

## Roadmap

**Medium term**
- Open MinisButler to VPN guests, limited to what concerns them: DMs about their own VPN connections, commands to see which apps and games are up.

**Long term**
- Back up MiniLab and MiniGate on each other, so that a dead disk loses nothing.

## Questions

Open a [GitHub issue](https://github.com/TitaniumTygerr/minilab/issues), whether it's about a design choice or adapting the setup to your own hardware.
