import discord_gleam/types/slash_command.{
  type SlashCommand, CommandOption, SlashCommand, StringChoice, StringOption,
}
import gleam/list
import minilab_helper/dictionaries/docker_services

// ── Types ────────────────────────────────────────────────────────────────

pub type CommandName {
  Status
  Resources
  Start
  Stop
  Restart
  Vpn
  MiniCraft
  Overview
}

// ── Definitions ──────────────────────────────────────────────────────────

fn service_option(description: String) -> slash_command.CommandOption {
  CommandOption(
    name: "service",
    description: description,
    type_: StringOption,
    required: True,
    options: [],
    choices: docker_services.to_discord_choices(
      docker_services.controllable_services(),
    )
      |> list.map(fn(choice) { StringChoice(name: choice.0, value: choice.1) }),
  )
}

pub fn command_definitions() -> List(#(CommandName, SlashCommand)) {
  [
    #(
      Status,
      SlashCommand(
        name: "status",
        description: "Affiche le statut de tous les services minilab",
        options: [],
      ),
    ),
    #(
      Resources,
      SlashCommand(
        name: "resources",
        description: "Affiche la consommation CPU/RAM et la température du RPi",
        options: [],
      ),
    ),
    #(
      Start,
      SlashCommand(name: "start", description: "Démarre un service", options: [
        service_option("Le service à démarrer"),
      ]),
    ),
    #(
      Stop,
      SlashCommand(name: "stop", description: "Arrête un service", options: [
        service_option("Le service à arrêter"),
      ]),
    ),
    #(
      Restart,
      SlashCommand(
        name: "restart",
        description: "Redémarre un service",
        options: [service_option("Le service à redémarrer")],
      ),
    ),
    #(
      Vpn,
      SlashCommand(
        name: "vpn",
        description: "Affiche les peers WireGuard actuellement connectés",
        options: [],
      ),
    ),
    #(
      MiniCraft,
      SlashCommand(
        name: "minicraft",
        description: "Affiche le statut et les ressources de l'imprimante MiniCraft",
        options: [],
      ),
    ),
    #(
      Overview,
      SlashCommand(
        name: "overview",
        description: "Vue d'ensemble du minilab : statut, ressources et VPN",
        options: [],
      ),
    ),
  ]
}

// ── Derived ──────────────────────────────────────────────────────────────

pub fn build_slash_commands() -> List(SlashCommand) {
  command_definitions()
  |> list.map(fn(pair) { pair.1 })
}
