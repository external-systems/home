# Clan inventory. The clan domain, addresses and builder addresses come
# from the values flake (`secrets`, the private external-systems/secrets;
# see flake.nix).
#
# No machine has `deploy.targetHost` here: the clan CLI would use it
# before anything else. It reaches a machine over a clan network, highest
# priority first: the tailnet (instance `tailnet`, 2500), then `internet`
# (2000, euc-hel-0). The last try is the machine's
# clan.core.networking.targetHost (nixosModules.deploy-address): its
# fixed address on the home LAN, or the address from `secrets`.
{
  lib,
  secrets,
}: let
  inherit (secrets) hosts;
  # The remote builder's sshd: its own port, which a ban leaves open.
  builderPort = 22998;
in {
  meta = {
    name = "home";
    description = "monorepo";
    domain = secrets.domains.primary;
  };

  # Tags, in order: machine type (pc/server), purpose (dev, gaming), users
  # (netsa, wife, matt). Hardware is not a tag: GPUs, Bluetooth and Wi-Fi
  # set themselves up from each machine's facter.json
  # (clanServices/tags/default.nix).
  machines = {
    # Andrew's PCs
    nixos = {
      tags = ["pc" "dev" "gaming" "netsa" "wife"];
    };
    kamrui-h1 = {
      tags = ["pc" "dev" "gaming" "netsa" "wife"];
    };
    ghost = {
      tags = ["pc" "dev" "netsa"];
    };
    # Wife's PCs
    hp-notebook = {
      tags = ["pc" "wife"];
    };
    # Shared PCs
    beelink = {
      tags = ["pc" "dev" "netsa" "matt"];
    };

    # Servers
    # Hetzner Robot (Xeon W-2295): remote builder and CI build box.
    euc-hel-0 = {
      tags = ["server"];
    };
  };

  # --- Clan Services --- #
  instances = {
    machine-type = {
      module = {
        input = "self";
        name = "@andrewthomaslee/machine-type";
      };
      roles = {
        pc.tags.pc = {};
        server.tags.server = {};
      };
    };

    tags = {
      module = {
        input = "self";
        name = "@andrewthomaslee/tags";
      };
      roles = {
        dev.tags.dev = {};
        gaming = {
          tags.gaming = {};
          # kamrui-h1 is a plain KDE desktop for netsa and wife by
          # default (own kernel, no Steam); the "steam" boot entry has
          # Steam in each one's own session. No Gaming Mode (that is for
          # the Steam Deck), no developer entry (a Kubernetes entry comes
          # later).
          machines.kamrui-h1.settings = {
            defaultEntry = "plain";
            gamingEntry = false;
            developerEntry = false;
            # Valve picks Proton Stable for these, which beats the
            # global GE-Proton default; a per-game tool beats Valve's.
            games = {
              "2357570" = {
                name = "Overwatch";
                compatTool = "GE-Proton";
                # Compiled shaders kept per game, with a 10 GB Mesa
                # cache instead of the ~1 GB default.
                env.PROTON_LOCAL_SHADER_CACHE = "1";
                wrappers = ["gamemoderun"];
              };
              "632360" = {
                name = "Risk of Rain 2";
                compatTool = "GE-Proton";
              };
            };
          };
        };
      };
    };

    # --- Remote builds (nixbuild.net-style) --- #
    # Every PC sends builds to euc-hel-0. The PCs are one trust domain
    # (root on each is the owner's), so the instance is trusted: an
    # untrusted builder refuses every input a client built itself, and
    # Nix does not fall back (clanServices L5). A trusted server serves
    # no other instance (DP-B1), so there is no CI key; CI would get its
    # own builder.
    remote-builder = {
      module = {
        input = "clanServices";
        name = "remote-builder";
      };
      roles = {
        server.machines.euc-hel-0.settings = {
          # The builder's address is its deploy host, without the user.
          address = lib.last (lib.splitString "@" hosts.euc-hel-0.targetHost);
          port = builderPort;
          trust = "trusted";
        };
        client.tags.pc = {};
      };
    };

    # --- Tailnet and binary cache --- #
    # Headscale on euc-hel-0, which joins its own tailnet tagged
    # tag:cache (no var: the server makes its own key). No GitHub runner
    # joins: CI checks nothing and uses no cache, so the CI tag is off
    # (ci.enable). The
    # PCs join as nodes of the `tailnet` user with the shared reusable key
    # in the var headscale-tailnet-authkey. Split DNS (D123): only
    # tail.<org> goes to MagicDNS, the PCs keep their LAN's DNS. The
    # client role brings the tray (on a graphical desktop) and the session
    # operator rule (D125). infrastructure's terranix machines join with
    # an ephemeral tag:infra-test key (1Password infrastructure-test,
    # item headscale-authkey) and reach the cache port only (D126).
    # Phones join with a reusable tag:phone key and reach nothing.
    # Behind the instance `front` below, which owns 80/443 on euc-hel-0
    # for Headscale only. STUN goes to Headscale itself.
    tailnet = {
      module = {
        input = "clanServices";
        name = "headscale";
      };
      roles = {
        server.machines.euc-hel-0.settings = {
          serverUrl = "https://hs.${secrets.domains.org}";
          tls = {
            mode = "ingress";
            ingress.instance = "front";
          };
          baseDomain = "tail.${secrets.domains.org}";
          overrideLocalDns = false;
          ci.enable = false;
          restrictedTags = {
            "tag:infra-test".reach = ["tag:cache:8080"];
            # Android phones, joined with a reusable
            # tag:phone key (1Password Personal, headscale-phone-authkey):
            # they reach no node; the tailnet users reach them (support).
            "tag:phone".reach = [];
          };
        };
        client = {
          machines.euc-hel-0.settings.tags = ["tag:cache"];
          # the PCs trust tailscale0 (the policy is the gate)
          tags.pc.settings.trustInterface = true;
        };
      };
    };

    # --- The front door of Headscale --- #
    # Traefik on euc-hel-0 ends TLS. CrowdSec reads its access log and
    # sshd's journal: an address that scans or guesses logins is dropped
    # in the firewall for four hours, SSH included. SSH stays open to
    # everybody else, not to the tailnet only: that may be away. CrowdSec
    # down: Traefik, Headscale and sshd do not depend on it, and there
    # are no new bans.
    front = {
      module = {
        input = "clanServices";
        name = "ingress";
      };
      roles.entry.machines.euc-hel-0.settings = {
        # checked over port 80: no DNS token
        certificates.default = "acme";
        acme.email = "hostmaster@${secrets.domains.org}";
        # would open 443/udp, which nothing here needs
        http3.enable = false;
        # As the headscale service limited nginx (its connLimit), at the
        # lowest rate this option has: a whole home shares one IPv4.
        limits.connections = {
          perSecond = 1;
          burst = 60;
        };
        crowdsec = {
          ssh.enable = true;
          # key logins only, and its log is not read
          exemptPorts.tcp = [builderPort];
          never = [
            # the tailnet, both families
            "100.64.0.0/10"
            "fd7a:115c:a1e0::/48"
            # private and link-local ranges
            "10.0.0.0/8"
            "172.16.0.0/12"
            "192.168.0.0/16"
            "169.254.0.0/16"
            "fc00::/7"
            "fe80::/10"
            # The home. A ban would cut it off from this Headscale. When
            # the provider changes the address: secrets, bump, deploy.
            secrets.networks.home-wan.ipv4.cidr
            secrets.networks.home-lan.ipv6.cidr
          ];
        };
      };
    };

    # attic on euc-hel-0, on tailscale0 only (clanServices D122). One
    # cache, `dev` (D127): the PCs and euc-hel-0 push every new store
    # path to it (watch-store) and pull from it, so what one machine
    # builds (and what euc-hel-0 builds for a PC) reaches the others.
    # The caches `public` and `private` and their CI tokens are gone
    # with the CI checks. The PCs' token is the shared var
    # attic-cache-push (from attic-cache-tokens/dev); euc-hel-0 mints
    # its own.
    cache = {
      module = {
        input = "clanServices";
        name = "attic";
      };
      roles = {
        server.machines.euc-hel-0.settings = {
          url = "http://euc-hel-0.tail.${secrets.domains.org}:8080";
          # everyClient = false: only the machines that push to it read it
          # (the service refuses a push to a cache every client reads).
          # What cache.nixos.org signs is not pushed again (the default
          # upstreamKeyNames).
          caches.dev = {
            public = false;
            everyClient = false;
          };
          tokens.dev = {
            pull = ["dev"];
            push = ["dev"];
          };
        };
        client = {
          machines.euc-hel-0.settings.push = "dev";
          tags.pc.settings.push = "dev";
        };
      };
    };

    # --- Create Users --- #
    # Admin
    root = {
      module.name = "users";
      roles.default = {
        settings = {
          user = "root";
          prompt = false;
        };
        tags = ["all"];
        extraModules = [./users/root];
      };
    };

    # Default User
    netsa = {
      module.name = "users";
      roles.default = {
        settings = {
          user = "netsa";
          prompt = true;
          share = true;
        };
        tags = ["netsa"];
        extraModules = [./users/netsa];
      };
    };

    # Default Wife
    wife = {
      module.name = "users";
      roles.default = {
        settings = {
          user = "wife";
          prompt = true;
          share = true;
        };
        tags = ["wife"];
        extraModules = [./users/wife];
      };
    };

    # Matt
    matt = {
      module.name = "users";
      roles.default = {
        settings = {
          user = "matt";
          prompt = true;
          share = true;
        };
        tags = ["matt"];
        extraModules = [./users/matt];
      };
    };

    trusted-nix-caches.roles.default.tags.all = {};

    # euc-hel-0 is on the internet: the clan CLI reaches it at its public
    # address when the tailnet does not answer (clan-core `internet`,
    # priority 2000, below the tailnet's 2500).
    internet.roles.default.machines.euc-hel-0.settings = {
      host = lib.last (lib.splitString "@" hosts.euc-hel-0.targetHost);
      inherit (hosts.euc-hel-0.ssh) user port;
    };
  };
}
