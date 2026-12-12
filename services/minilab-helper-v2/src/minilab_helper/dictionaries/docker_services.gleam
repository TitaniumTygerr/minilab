import gleam/list
import minilab_helper/dictionaries/service_categories.{
  type ServiceCategory, Apps, DevTools, Game, Interface, Network, Utils, WebApps,
}

// ── Types ────────────────────────────────────────────────────────────────

pub type ServiceName {
  Valheim
  Cobblemon
  ProjectZomboid
  PingvinShare
  RollerDerbyScoreboard
  Jellyfin
  Nextcloud
  Vaultwarden
  Gitea
  MinilabHelper
  UptimeKuma
  Dockge
  DockerSocketProxy
  GithubRunner
  Mariadb
  Wireguard
  Pihole
  Cloudflared
  Swag
  Duckdns
  Backup
  Reboot
}

pub type ServiceDefinition {
  ServiceDefinition(
    container_name: String,
    label: String,
    emoji: String,
    category: ServiceCategory,
    controllable: Bool,
    monitored: Bool,
  )
}

// ── Registry ─────────────────────────────────────────────────────────────

pub fn services() -> List(#(ServiceName, ServiceDefinition)) {
  [
    #(Valheim, ServiceDefinition("valheim", "Valheim", "🌲", Game, True, True)),
    #(
      Cobblemon,
      ServiceDefinition("cobblemon", "Cobblemon", "🎊", Game, True, True),
    ),
    #(
      ProjectZomboid,
      ServiceDefinition(
        "project-zomboid",
        "Project Zomboid",
        "🧟",
        Game,
        True,
        True,
      ),
    ),
    #(
      PingvinShare,
      ServiceDefinition(
        "pingvin-share",
        "Pingvin Share",
        "🐧",
        WebApps,
        False,
        True,
      ),
    ),
    #(
      RollerDerbyScoreboard,
      ServiceDefinition(
        "rollerderbyscoreboard",
        "RD Scoreboard",
        "🛼",
        Apps,
        True,
        True,
      ),
    ),
    #(
      Jellyfin,
      ServiceDefinition("jellyfin", "Jellyfin", "🪼", Apps, True, True),
    ),
    #(
      Nextcloud,
      ServiceDefinition("nextcloud", "Nextcloud", "📁", WebApps, False, True),
    ),
    #(
      Vaultwarden,
      ServiceDefinition("vaultwarden", "Vaultwarden", "🔐", WebApps, False, True),
    ),
    #(Gitea, ServiceDefinition("gitea", "Gitea", "🍵", Apps, True, True)),
    #(
      MinilabHelper,
      ServiceDefinition(
        "minilab-helper-v2",
        "Minilab Helper",
        "🤖",
        Interface,
        False,
        True,
      ),
    ),
    #(
      UptimeKuma,
      ServiceDefinition(
        "uptime-kuma",
        "Uptime Kuma",
        "📈",
        Interface,
        False,
        True,
      ),
    ),
    #(
      Dockge,
      ServiceDefinition("dockge", "Dockge", "🐳", Interface, False, True),
    ),
    #(
      DockerSocketProxy,
      ServiceDefinition(
        "docker-socket-proxy",
        "Docker Socket Proxy",
        "🔌",
        Utils,
        False,
        True,
      ),
    ),
    #(
      GithubRunner,
      ServiceDefinition(
        "github-runner",
        "GitHub Runner",
        "🐙",
        DevTools,
        False,
        True,
      ),
    ),
    #(
      Mariadb,
      ServiceDefinition("mariadb", "MariaDB", "🦭", DevTools, False, True),
    ),
    #(
      Wireguard,
      ServiceDefinition("wireguard", "WireGuard", "🔒", Network, False, True),
    ),
    #(Pihole, ServiceDefinition("pihole", "Pi-hole", "🕳️", Network, False, True)),
    #(
      Cloudflared,
      ServiceDefinition("cloudflared", "Cloudflared", "☁️", Network, False, True),
    ),
    #(Swag, ServiceDefinition("swag", "SWAG", "🔀", Network, False, True)),
    #(
      Duckdns,
      ServiceDefinition("duckdns", "DuckDNS", "🦆", Network, False, True),
    ),
    #(Backup, ServiceDefinition("backup", "Backup", "💾", Utils, False, True)),
    #(
      Reboot,
      ServiceDefinition("reboot", "Reboot mensuel", "🔄", Utils, False, True),
    ),
  ]
}

pub fn get_service(name: ServiceName) -> ServiceDefinition {
  let assert Ok(definition) = list.key_find(services(), name)
  definition
}

pub fn service_name_to_string(name: ServiceName) -> String {
  case name {
    Valheim -> "valheim"
    Cobblemon -> "cobblemon"
    ProjectZomboid -> "projectzomboid"
    PingvinShare -> "pingvinshare"
    RollerDerbyScoreboard -> "rollerderbyscoreboard"
    Jellyfin -> "jellyfin"
    Nextcloud -> "nextcloud"
    Vaultwarden -> "vaultwarden"
    Gitea -> "gitea"
    MinilabHelper -> "minilabhelper"
    UptimeKuma -> "uptimekuma"
    Dockge -> "dockge"
    DockerSocketProxy -> "dockersocketproxy"
    GithubRunner -> "githubrunner"
    Mariadb -> "mariadb"
    Wireguard -> "wireguard"
    Pihole -> "pihole"
    Cloudflared -> "cloudflared"
    Swag -> "swag"
    Duckdns -> "duckdns"
    Backup -> "backup"
    Reboot -> "reboot"
  }
}

pub fn service_name_from_string(value: String) -> Result(ServiceName, Nil) {
  case value {
    "valheim" -> Ok(Valheim)
    "cobblemon" -> Ok(Cobblemon)
    "projectzomboid" -> Ok(ProjectZomboid)
    "pingvinshare" -> Ok(PingvinShare)
    "rollerderbyscoreboard" -> Ok(RollerDerbyScoreboard)
    "jellyfin" -> Ok(Jellyfin)
    "nextcloud" -> Ok(Nextcloud)
    "vaultwarden" -> Ok(Vaultwarden)
    "gitea" -> Ok(Gitea)
    "minilabhelper" -> Ok(MinilabHelper)
    "uptimekuma" -> Ok(UptimeKuma)
    "dockge" -> Ok(Dockge)
    "dockersocketproxy" -> Ok(DockerSocketProxy)
    "githubrunner" -> Ok(GithubRunner)
    "mariadb" -> Ok(Mariadb)
    "wireguard" -> Ok(Wireguard)
    "pihole" -> Ok(Pihole)
    "cloudflared" -> Ok(Cloudflared)
    "swag" -> Ok(Swag)
    "duckdns" -> Ok(Duckdns)
    "backup" -> Ok(Backup)
    "reboot" -> Ok(Reboot)
    _ -> Error(Nil)
  }
}

// ── Derived ──────────────────────────────────────────────────────────────

pub fn all_services() -> List(ServiceName) {
  services()
  |> list.map(fn(pair) { pair.0 })
}

pub fn monitored_services() -> List(ServiceName) {
  services()
  |> list.filter(fn(pair) { pair.1.monitored })
  |> list.map(fn(pair) { pair.0 })
}

pub fn controllable_services() -> List(ServiceName) {
  services()
  |> list.filter(fn(pair) { pair.1.controllable })
  |> list.map(fn(pair) { pair.0 })
}

pub fn group_by_category(
  services: List(ServiceName),
) -> List(#(ServiceCategory, List(ServiceName))) {
  service_categories.category_order()
  |> list.map(fn(category) {
    #(
      category,
      list.filter(services, fn(service) {
        get_service(service).category == category
      }),
    )
  })
  |> list.filter(fn(pair) { pair.1 != [] })
}

pub fn to_discord_choices(
  services: List(ServiceName),
) -> List(#(String, String)) {
  list.map(services, fn(name) {
    let definition = get_service(name)
    #(
      definition.emoji <> "  " <> definition.label,
      service_name_to_string(name),
    )
  })
}
