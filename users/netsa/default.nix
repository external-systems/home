{inputs, ...}: {
  nix.settings = {
    allowed-users = ["netsa"];
    # modules' hostSpec.services.nix trusts only root.
    trusted-users = ["netsa"];
  };
  users.users.netsa = {
    isNormalUser = true;
    home = "/home/netsa";
    description = "husband";
    extraGroups = [
      "docker"
      "wheel"
      "networkmanager"
      "audio"
      "libvirtd"
      "tty"
      "dialout"
      "video"
      "input"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOb4q9LWJR54SzRkfmsA5KWA5/SDEG853oFC8TVilCW/"
    ];
  };

  # home-manager: the user's own environment.
  # For Andrew's PCs
  home-manager.users.netsa = {
    config,
    pkgs,
    ...
  }: let
    # The Storage Box mount below; the aliases write into it.
    box = config.homeSpec.programs.storagebox.boxes.helsinki-box;
  in {
    imports = [
      inputs.modules.homeModules.default
      ./claude-auto-mode.nix
      ../shared/office.nix
      ../shared/plasma.nix
    ];
    config = {
      # homeSpec options
      homeSpec = {
        xdg.enable = true;
        # AI coding agents: the skills tree is wired into every enabled
        # agent. The base preset (core) plus every custom skill in
        # external-systems/skills (own-all). Add external picks from
        # skills.lib.selections here, e.g. `++ selections.anthropic`.
        # Every agent also gets the machine context, the org ground rules
        # (modules' groundRules, on by default) and the text below.
        agents = {
          instructions.text = ''
            The user is andrewthomaslee, owner of the external-systems GitHub org, and technical.
            They have dyslexia: read misspellings and typos by intent, never correct or comment on spelling, and ask only when a word is truly ambiguous.
            Prefer short sentences and scannable lists.
            Load the external-systems skill before any work in ~/external-systems.
          '';
          kimi.enable = true;
          pi.enable = true;
          claude.enable = true;
          opencode.enable = true;
          machineContext = {
            repoOwner = "external-systems";
            repoName = "home";
            repoPath = "external-systems/home";
          };
          skills.preset = "full";
          # GitHub MCP via the local stdio server + the per-user clan-var
          # PAT ("github-netsa", generator declared by nixosModules/git.nix
          # for any user with a token consumer). The default "oauth" only
          # works for opencode's browser flow and — worse — pi/kimi/claude's
          # PAT wrapper has no token at all under "oauth".
          mcp = {
            github.auth = "pat";
            artifacthub.enable = true;
            varlock-docs.enable = true;
          };
        };
        programs = {
          # Headroom context-compression proxy (systemd user service on
          # 127.0.0.1:8787): every agent gets the headroom MCP server and
          # its provider traffic is rerouted (homeSpec.agents.mcp.headroom).
          # The OpenAI wire pipeline is pinned at kimi-code's managed
          # service so the kimi reroute (KIMI_CODE_BASE_URL) lands on the
          # right upstream; Anthropic keeps the default api.anthropic.com.
          headroom = {
            enable = true;
            proxy = {
              openaiApiUrl = "https://api.kimi.ai/coding/v1";
              # Nothing lossy: headroom protects Read by default but not
              # Bash, and its ML compressor (Kompress) dropped words from
              # files an agent read with cat or grep. Only format-native
              # lossless compaction stays.
              extraArgs = ["--protect-tool-results" "Bash" "--disable-kompress" "--disable-kompress-fallback" "--lossless"];
            };
          };
          plasma-manager.enable = true;
          docker.enable = true;
          devenv.enabled = true;
          firefox.enable = true;
          ghostty.enable = true;
          git = {
            enable = true;
            userName = "andrewthomaslee";
            userEmail = "andrew@external.systems";
            # No signingKey here: ssh.clanKey makes the clan-generated
            # "user-ssh-netsa" keypair the default signing key once
            # generated. Upload the pub half to GitHub as a signing key to
            # keep the verified badge.
            # Declarative github.com auth (HTTPS credential helper +
            # GH_TOKEN) via the per-user "github-netsa" clan var — the same
            # token feeds the github MCP wrapper. The deployed path is
            # supplied by nixosModules/git.nix; githubAuth is off by
            # default for every other user.
            # githubAuth.nix: the same PAT as nix access-tokens, in this
            # user's ~/.config/nix/nix.conf only (derived clan var
            # "nix-access-tokens-netsa"; the system nix.conf is untouched).
            githubAuth = {
              enabled = true;
              nix.enable = true;
            };
          };
          k9s.enable = true;
          ksshaskpass.enable = true;
          media.enable = true;
          password-store.enable = true;
          shell.enable = true;
          ssh = {
            enable = true;
            # Clan-generated per-user keypair (user-ssh-netsa): git's
            # default signing key once generated. The default
            # ~/.ssh/id_ed25519 stays untouched.
            clanKey.enabled = true;
          };
          starship.enable = true;
          # Hetzner Storage Box helsinki-box: the main account (the id
          # lives in external-systems/secrets), its root mounted at
          # ~/storagebox/helsinki-box on login and reachable as the ssh
          # alias storagebox-helsinki-box. Key: the clan var
          # storagebox-ssh-netsa; install its public half on the box once
          # (command in modules' nixosModules/storagebox.nix).
          storagebox = {
            enabled = true;
            boxes.helsinki-box = {
              inherit (inputs.secrets.values.storageboxes.helsinki-box) user host port;
            };
          };
          # VSCodium with every language and the cluster tooling, the
          # built-in Red theme, a dyslexia-friendly font and the layout
          # tweaks. Claude and direnv are on by default.
          vscodium = {
            enable = true;
            theme = {
              color = "Red";
              # Atkinson Hyperlegible Mono (Braille Institute): letters
              # that can't be mistaken for each other (b/d, I/l/1, 0/O),
              # with extra line and letter spacing for easier reading.
              font = {
                family = "'Atkinson Hyperlegible Mono', monospace";
                package = pkgs.atkinson-hyperlegible-mono;
                size = 15;
                lineHeight = 1.6;
                letterSpacing = 0.5;
              };
            };
            tweaks.enable = true;
            remoteSsh.enable = true;
            envSpec.enable = true;
            todoTree.enable = true;
            githubActions.enable = true;
            languages = {
              nix = {
                enable = true;
                # nixd's user-wide option source; the repo's own
                # .vscode/settings.json still wins inside it.
                flake = "${config.home.homeDirectory}/external-systems/home";
              };
              go.enable = true;
              shell.enable = true;
              markdown.enable = true;
              python.enable = true;
              rust.enable = true;
              gleam.enable = true;
              zig.enable = true;
              web.enable = true;
              yaml.enable = true;
            };
            kubernetes.enable = true;
            containers.enable = true;
          };
          # Pairs with the NixOS service (kamrui-h1); manages
          # ~/.config/whisper-dictation/config.yaml. The Samsers KT06
          # bluetooth keyboard is pinned for push-to-talk (upstream
          # watches exactly one device); Super+Semicolon per its compact
          # layout.
          whisper-dictation = {
            enable = true;
            # inputDevice = "Samsers KT06";
            hotkey = {
              modifiers = ["super"];
              key = "semicolon";
            };
          };
        };
      };
      # netsa's own pinned apps, after everyone's (users/shared/plasma.nix).
      shared.plasma.launchers = [
        "applications:discord.desktop"
        "applications:com.anthropic.Claude.desktop"
        "applications:spotify.desktop"
        "applications:freelens.desktop"
        "applications:md.obsidian.Obsidian.desktop"
        "applications:org.prismlauncher.PrismLauncher.desktop"
      ];
      # Vaults the 1Password SSH agent offers keys from. Without this file
      # it offers only the default vault; with it, only what is listed, so
      # Private stays. infrastructure-test holds admin-ssh, the infra clan's
      # root key for its test machines (one vault per environment,
      # external-systems/infrastructure D41; add infrastructure-mgmt here
      # once that vault exists). Hetzner, in the Netsam.com LLC account,
      # holds "Hetzner - Netsam LLC", the root key of
      # external-systems/hetzner-infrastructure's machines; a vault of
      # another account needs its `account`. A vault renamed in 1Password must be
      # renamed here too, or the agent stops offering its keys. ssh reaches the agent through /etc/ssh/ssh_config
      # (modules' onepassword sshAgent).
      xdg.configFile."1Password/ssh/agent.toml".text = ''
        [[ssh-keys]]
        vault = "Private"

        [[ssh-keys]]
        vault = "infrastructure-test"

        [[ssh-keys]]
        vault = "Hetzner"
        account = "Netsam.com LLC"
      '';
      # The public half of admin-ssh (1Password, vault infrastructure-test), so ssh
      # can ask the agent for that one key.
      home.file = {
        ".ssh/infrastructure-admin.pub".text = ''
          ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIISQ7Pk9MXpD3ygKORPdmwA0YjaVoxU/u3LPksh6JBc6 admin-ssh
        '';
        # The public half of "Hetzner - Netsam LLC" (vault Hetzner), the
        # same as hetzner-infrastructure's keys/admin.pub.
        ".ssh/netsam-admin.pub".text = ''
          ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG5Fq2L1bdgaAiPMkL3OdsF48R1xaXKnY/8OukbPG+kI Hetzner - Netsam LLC
        '';
      };
      programs = {
        # Personal aliases (modules' shell module ships none of these).
        bash.shellAliases = {
          fabric-backup = "rsync -av --progress --delete kamrui-h1:/srv/minecraft/fabric/world/ ${box.mountPoint}/BACKUPS/minecraft/fabric/world/";
          fabric-backup-local = "rsync -av --progress --delete /srv/minecraft/fabric/world/ ${box.mountPoint}/Backups/fabric/world/";
          # Straight over ssh (the storagebox-helsinki-box alias), not the
          # mount.
          obsidian-pull = "rsync -avz storagebox-helsinki-box:/home/PRIVATE/OBSIDIAN/Main/ ~/Desktop/Main/";
          kubefetch-latest = ''nix run "https://flakehub.com/f/andrewthomaslee/kubefetch/*"'';
        };
        # The infra clan's machines (external-systems/infrastructure): offer
        # only admin-ssh. The 1Password agent holds more keys than sshd's
        # MaxAuthTries (6), and admin-ssh may come last.
        ssh.settings = {
          "*.infra.external.systems" = {
            User = "root";
            IdentityFile = "~/.ssh/infrastructure-admin.pub";
            IdentitiesOnly = true;
          };
          # Netsam's machines (external-systems/hetzner-infrastructure) by
          # name, bare or as a tailnet name (netsam-prod-fsn1-mng-0,
          # netsam-prod-fsn1-mng-0.<tailnet>): offer only their key.
          # Addresses stay in that repo; its `deploy` pins the key itself.
          "netsam-*" = {
            User = "root";
            IdentityFile = "~/.ssh/netsam-admin.pub";
            IdentitiesOnly = true;
          };
        };
      };
      # Home Options. Personal tools only: the shared dev apps come from
      # the dev tag (clanServices/tags/dev.nix), the nix toolchain from
      # vscodium.languages.nix.
      home.packages = with pkgs; [
        moscripts
        asciinema
        kalker
        # DualSense controller settings (lightbar, battery, triggers).
        dualsensectl
        # Only netsa gets Tor Browser; it left the pc role's system apps.
        tor-browser
      ];
    };
  };
}
