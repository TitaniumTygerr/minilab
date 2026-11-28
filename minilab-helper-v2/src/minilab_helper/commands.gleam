import booklet
import discord_gleam
import discord_gleam/bot
import discord_gleam/discord/snowflake.{type Snowflake}
import discord_gleam/types/interaction
import discord_gleam/types/message
import discord_gleam/ws/packets/interaction_create.{
  type InteractionCreatePacketData, ApplicationCommand,
}
import gleam/option.{None, Some}
import gleam/order
import gleam/string
import logging
import minilab_helper/commands/handlers
import minilab_helper/dictionaries/commands.{build_slash_commands}
import minilab_helper/docker
import minilab_helper/wireguard.{type WireGuardState}

pub fn register_commands(bot: bot.Bot) -> Nil {
  case
    discord_gleam.bulk_overwrite_global_commands(bot, build_slash_commands())
  {
    Ok(_) ->
      logging.log(
        logging.Info,
        "[Commands] Commandes slash enregistrées globalement.",
      )
    Error(err) ->
      logging.log(
        logging.Error,
        "[Commands] Erreur enregistrement commandes: " <> string.inspect(err),
      )
  }
}

pub fn handle_interaction(
  client: docker.Client,
  bot: bot.Bot,
  owner_id: Snowflake(snowflake.User),
  wireguard_state: booklet.Booklet(WireGuardState),
  pkt: InteractionCreatePacketData,
) -> Nil {
  case is_owner(pkt, owner_id) {
    False -> reject_unauthorized(pkt)
    True ->
      case pkt.data {
        ApplicationCommand(name: name, ..) ->
          dispatch(client, bot, owner_id, wireguard_state, name, pkt)
        _ -> Nil
      }
  }
}

fn dispatch(
  client: docker.Client,
  bot: bot.Bot,
  owner_id: Snowflake(snowflake.User),
  wireguard_state: booklet.Booklet(WireGuardState),
  name: String,
  pkt: InteractionCreatePacketData,
) -> Nil {
  case name {
    "status" -> handlers.handle_status(client, pkt)
    "resources" -> handlers.handle_resources(client, pkt)
    "start" -> handlers.handle_start(client, bot, owner_id, pkt)
    "stop" -> handlers.handle_stop(client, bot, owner_id, pkt)
    "restart" -> handlers.handle_restart(client, bot, owner_id, pkt)
    "shutdown" -> handlers.handle_shutdown(client, bot, owner_id, pkt)
    "vpn" -> handlers.handle_vpn(wireguard_state, pkt)
    "miniprint" -> handlers.handle_miniprint(wireguard_state, pkt)
    "overview" -> handlers.handle_overview(client, wireguard_state, pkt)
    _ -> Nil
  }
}

// ── Authorization ────────────────────────────────────────────────────────

fn is_owner(
  pkt: InteractionCreatePacketData,
  owner_id: Snowflake(snowflake.User),
) -> Bool {
  case pkt.user, pkt.member {
    Some(user), _ -> snowflake.compare(user.id, owner_id) == order.Eq
    None, Some(member) ->
      snowflake.compare(member.user.id, owner_id) == order.Eq
    None, None -> False
  }
}

fn reject_unauthorized(pkt: InteractionCreatePacketData) -> Nil {
  let _ =
    interaction.send_message(
      pkt,
      message: message.new("🚫 Tu n'es pas autorisé à utiliser cette commande."),
      ephemeral: True,
    )
  Nil
}
