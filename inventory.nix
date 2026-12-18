# Clan inventory. The clan domain, deploy targets and builder addresses
# come from the values flake (`secrets`, the private external-systems/secrets; see
# flake.nix).
{
  lib,
  secrets,
}: let
  inherit (secrets) hosts;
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
      deploy.targetHost = hosts.nixos.targetHost;
      tags = ["pc" "dev" "gaming" "netsa" "wife"];
    };
    kamrui-h1 = {
      deploy.targetHost = hosts.kamrui-h1.targetHost;
      tags = ["pc" "dev" "gaming" "netsa" "wife"];
    };
    ghost = {
      deploy.targetHost = hosts.ghost.targetHost;
      tags = ["pc" "dev" "netsa"];
    };
    # Wife's PCs
    hp-notebook = {
      deploy.targetHost = hosts.hp-notebook.targetHost;
      tags = ["pc" "wife"];
    };
    # Shared PCs
    beelink = {
      deploy.targetHost = hosts.beelink.targetHost;
      tags = ["pc" "dev" "netsa" "matt"];
    };

    # Servers
    # Hetzner Robot (Xeon W-2295): remote builder and CI build box.
    euc-hel-0 = {
      deploy.targetHost = hosts.euc-hel-0.targetHost;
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
          trust = "trusted";
        };
        client.tags.pc = {};
      };
    };

    # --- Tailnet and binary cache (CI time) --- #
    # Headscale on euc-hel-0, which joins its own tailnet tagged
    # tag:cache (no var: the server makes its own key). GitHub runners
    # join with an ephemeral tag:ci key (org secret HEADSCALE_CI_AUTHKEY)
    # and reach the attic port and nothing else (clanServices D121). The
    # PCs join as nodes of the `tailnet` user with the shared reusable key
    # in the var headscale-tailnet-authkey. Split DNS (D123): only
    # tail.<org> goes to MagicDNS, the PCs keep their LAN's DNS. The
    # client role brings the tray (on a graphical desktop) and the session
    # operator rule (D125). infrastructure's terranix machines join with
    # an ephemeral tag:infra-test key (1Password infrastructure-test,
    # item headscale-authkey) and reach the cache port only (D126).
    # Phones join with a reusable tag:phone key and reach nothing.
    # Behind the host's nginx (D128), which owns 80/443 on euc-hel-0 so
    # test services (MDMesh) share them; ACME settings in its
    # configuration.nix.
    tailnet = {
      module = {
        input = "clanServices";
        name = "headscale";
      };
      roles = {
        server.machines.euc-hel-0.settings = {
          serverUrl = "https://hs.${secrets.domains.org}";
          tls.mode = "nginx";
          baseDomain = "tail.${secrets.domains.org}";
          overrideLocalDns = false;
          restrictedTags = {
            "tag:infra-test".reach = ["tag:cache:8080"];
            # MDMesh-managed Android phones, joined with a reusable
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

    # attic on euc-hel-0, on tailscale0 only (clanServices D122): CI's
    # merge-queue runs push, every run pulls. Caches `public` and
    # `private`; tokens in the var attic-cache-tokens. The `dev` cache
    # (D127): the PCs and euc-hel-0 push every new store path to it
    # (watch-store), so what euc-hel-0 builds for one PC reaches the
    # others; only they read it, never CI. The PCs' token is the shared
    # var attic-cache-push (from attic-cache-tokens/dev); euc-hel-0 mints
    # its own.
    cache = {
      module = {
        input = "clanServices";
        name = "attic";
      };
      roles = {
        server.machines.euc-hel-0.settings = {
          url = "http://euc-hel-0.tail.${secrets.domains.org}:8080";
          caches = {
            public.public = true;
            private.public = false;
            dev = {
              public = false;
              everyClient = false;
              # what came from upstream or from CI is not pushed again
              upstreamKeyNames = ["cache.nixos.org-1" "cache-public-1" "cache-private-1"];
            };
          };
          tokens = {
            ci-public = {
              pull = ["public"];
              push = ["public"];
            };
            ci-private = {
              pull = ["public" "private"];
              push = ["private"];
            };
            pull-private.pull = ["public" "private"];
            dev = {
              pull = ["public" "private" "dev"];
              push = ["dev"];
            };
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
          share = true;
        };
        tags = ["matt"];
        extraModules = [./users/matt];
      };
    };

    trusted-nix-caches.roles.default.tags.all = {};
  };
}
