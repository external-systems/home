# How the clan CLI reaches a machine when no clan network does, and the
# fixed address that makes that possible on the home LAN.
#
# `clan ssh`, `clan machines update` and `deploy` try the clan networks
# first (the tailnet, then `internet` for euc-hel-0; inventory.nix). The
# last try is clan.core.networking.targetHost, set here from the values
# flake (`secrets`), so no address lives in this repo:
# - a machine with `hosts.<m>.addresses.lan-fixed`: that address. It lies
#   in a private IPv6 prefix (networks.<its network>) the home LAN
#   machines share, so it does not change when the provider's prefix or
#   a DHCP lease does.
# - any other machine: `hosts.<m>.targetHost`.
#
# The fixed address is put on the machine's default-route link, next to
# what the router hands out (SLAAC, DHCPv6, DHCPv4 stay as they are):
# a wired dongle, the built-in port or the Wi-Fi, whichever carries the
# default route. Only machines that hold an address in the prefix reach
# it: it is not routed and the router does not know it.
{lib, ...}: {
  flake.nixosModules.deploy-address = {
    config,
    pkgs,
    secrets,
    ...
  }: let
    machine = config.clan.core.settings.machine.name;
    host = secrets.hosts.${machine} or {};
    fixed = host.addresses.lan-fixed or null;
    prefixLength = lib.last (lib.splitString "/" secrets.networks.${fixed.network}.ipv6.cidr);
    cidr = "${fixed.address}/${prefixLength}";
    port = lib.optionalString (host.ssh.port != 22) ":${toString host.ssh.port}";

    # Idempotent: the address on the first physical link with a default
    # route, and on no other link (two links on one LAN would both claim
    # it). Tunnels and bridges have no /sys/class/net/<dev>/device.
    place = pkgs.writeShellScript "lan-fixed-address" ''
      set -u
      PATH=${lib.makeBinPath [pkgs.iproute2 pkgs.gawk pkgs.coreutils]}
      link=""
      for dev in $( (ip -6 route show default; ip -4 route show default) | awk '{for (i = 1; i < NF; i++) if ($i == "dev") print $(i + 1)}'); do
        if [ -e "/sys/class/net/$dev/device" ]; then
          link=$dev
          break
        fi
      done
      [ -n "$link" ] || exit 0
      for dev in $(ip -6 -o addr show to ${fixed.address}/128 | awk '{print $2}'); do
        [ "$dev" = "$link" ] || ip -6 addr del ${cidr} dev "$dev" || true
      done
      ip -6 addr replace ${cidr} dev "$link"
    '';
  in
    lib.mkMerge [
      {
        clan.core.networking.targetHost = lib.mkDefault (
          if fixed != null
          then "${host.ssh.user}@[${fixed.address}]${port}"
          else host.targetHost or null
        );
      }

      (lib.mkIf (fixed != null) {
        # At boot and at every deploy; a failure never blocks either.
        systemd.services.lan-fixed-address = {
          description = "The machine's fixed address on the home LAN";
          wantedBy = ["multi-user.target"];
          wants = ["network-online.target"];
          after = ["network-online.target"];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = place;
          };
        };

        # NetworkManager drops the address when a link reconnects, and
        # the default route may move to another link (a dongle plugged
        # in): place it again on every link event.
        networking.networkmanager.dispatcherScripts = lib.mkIf config.networking.networkmanager.enable [
          {
            source = pkgs.writeShellScript "lan-fixed-address-dispatch" ''
              case "''${2:-}" in
                up | down | dhcp4-change | dhcp6-change | connectivity-change) exec ${place} ;;
              esac
            '';
            type = "basic";
          }
        ];
      })
    ];
}
