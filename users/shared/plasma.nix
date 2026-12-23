# The Plasma desktop netsa, matt and wife share: global shortcuts, the
# Windows-style screenshot keys, three numbered virtual desktops and one
# bottom panel on every screen. Read from netsa's hand-made settings with
# plasma-manager's rc2nix, keeping only the deliberate choices.
#
# Everything set here is written again at every login: a shortcut changed
# in System Settings comes back, and the panel layout is rebuilt from this
# file (hand edits to the panel are lost). What is not set here stays
# editable. The panel pins a few apps for everyone, then each user's own
# (shared.plasma.launchers), then Steam in a boot entry that has it. The
# wallpaper is per user (programs.plasma.workspace.wallpaper).
{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}: let
  cfg = config.shared.plasma;
  # Every user's pins: the shared apps, the user's own, then Steam where
  # the booted entry has it (kamrui-h1's "steam" entry is a configuration
  # of its own, so the pin comes and goes with the entry).
  launchers =
    [
      "applications:systemsettings.desktop"
      "applications:com.onepassword.OnePassword.desktop"
      "applications:zen.desktop"
    ]
    ++ cfg.launchers
    ++ lib.optional osConfig.programs.steam.enable "applications:steam.desktop";
  # 0 is no limit: redraw on every sample of KDE's daemon (ksystemstats,
  # every 500 ms, fixed in its code). A limit of 500 would drop each sample
  # that comes a moment early and show some a second apart.
  updateRateLimit = 0;
  hasSwap = osConfig.zramSwap.enable || osConfig.swapDevices != [];
  # One panel system monitor (a KDE preset applet); sensor ids are Plasma's.
  monitor = name: title: chartFace: sensors: colors: {
    name = "org.kde.plasma.systemmonitor.${name}";
    config = {
      Appearance = {
        inherit title chartFace updateRateLimit;
      };
      Sensors.highPrioritySensorIds = builtins.toJSON sensors;
      SensorColors = colors;
    };
  };
  # The machine's data filesystems, from its disko layout (fileSystems):
  # one per device, by its shortest mount point, without /boot. The disk
  # monitor shows a bar for each.
  diskMounts = let
    data = lib.filterAttrs (_: fs: lib.elem fs.fsType ["btrfs" "ext4" "f2fs" "xfs"]) osConfig.fileSystems;
    shortest = mounts: lib.head (lib.sort (a: b: lib.stringLength a < lib.stringLength b) mounts);
  in
    lib.sort lib.lessThan (map shortest (lib.attrValues (lib.groupBy (mount: data.${mount}.device) (lib.attrNames data))));
  diskColors = ["170,0,255" "61,174,233" "233,120,61" "0,200,120"];
  # Swap in use (zram and disk together), drawn like the CPU ring. KDE has
  # no swap preset, so this is the plain applet with what a preset sets.
  swapMonitor = {
    name = "org.kde.plasma.systemmonitor";
    config = {
      Appearance = {
        inherit updateRateLimit;
        title = "Swap Usage";
        chartFace = "org.kde.ksysguard.piechart";
      };
      Sensors = {
        highPrioritySensorIds = builtins.toJSON ["memory/swap/usedPercent"];
        totalSensors = builtins.toJSON ["memory/swap/usedPercent"];
        lowPrioritySensorIds = builtins.toJSON ["memory/swap/used" "memory/swap/total"];
      };
      SensorColors."memory/swap/usedPercent" = "0,200,120";
      "org.kde.ksysguard.piechart/General" = {
        rangeAuto = false;
        rangeFrom = 0;
        rangeTo = 100;
      };
    };
  };
in {
  options.shared.plasma.launchers = lib.mkOption {
    type = with lib.types; listOf str;
    default = [];
    example = ["applications:com.mitchellh.ghostty.desktop"];
    description = ''
      This user's own apps on the panel's task manager, as
      applications:<desktop file id>, after the ones pinned for everyone.
      Apps pinned by hand are lost when the panel is rebuilt.
    '';
  };

  config.programs.plasma = {
    # Points the disk monitor at diskMounts. KDE keys its disk sensors by
    # filesystem UUID, which exists only once a disk is formatted, so it is
    # looked up at login: nothing to configure per machine or after a
    # reinstall. The "all disks" sensor in the panel below is the fallback;
    # it has no value on a machine with an LVM or LUKS partition, which
    # KDE's daemon lists with a size but no usage. Runs after the panel
    # script (priority 2), which restarts plasmashell when it rebuilt the
    # panel; at any other login it writes the values already there.
    startup.startupScript.disk-monitor = {
      priority = 3;
      runAlways = true;
      text = ''
        disks=""
        add() {
          uuid=$(${lib.getExe' pkgs.util-linux "findmnt"} --noheadings --first-only --output UUID --mountpoint "$1")
          if [ -n "$uuid" ]; then
            disks="$disks{uuid: \"$uuid\", label: \"$2\", color: \"$3\"},"
          fi
        }
        ${lib.concatImapStringsSep "\n" (i: mount:
          lib.escapeShellArgs [
            "add"
            mount
            (
              if mount == "/"
              then "System"
              else mount
            )
            (lib.elemAt diskColors (lib.mod (i - 1) (lib.length diskColors)))
          ])
        diskMounts}
        if [ -n "$disks" ]; then
          qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
            const disks = [$disks];
            const sensor = (disk, name) => 'disk/' + disk.uuid + '/' + name;
            const used = disks.map((disk) => sensor(disk, 'usedPercent'));
            panels().forEach((panel) => panel.widgets('org.kde.plasma.systemmonitor.diskusage').forEach((widget) => {
              widget.currentConfigGroup = ['Sensors'];
              widget.writeConfig('highPrioritySensorIds', JSON.stringify(used));
              widget.writeConfig('totalSensors', JSON.stringify([used[0]]));
              widget.writeConfig('lowPrioritySensorIds', JSON.stringify(disks.map((disk) => sensor(disk, 'used')).concat(disks.map((disk) => sensor(disk, 'total')))));
              widget.currentConfigGroup = ['SensorLabels'];
              disks.forEach((disk) => widget.writeConfig(sensor(disk, 'usedPercent'), disk.label));
              widget.currentConfigGroup = ['SensorColors'];
              disks.forEach((disk) => widget.writeConfig(sensor(disk, 'usedPercent'), disk.color));
            }));
          "
        fi
      '';
    };

    # Default wallpaper; a user's profile sets its own to override it.
    workspace.wallpaper = lib.mkDefault "${pkgs.kdePackages.plasma-workspace-wallpapers}/share/wallpapers/Mountain/";

    kwin = {
      virtualDesktops = {
        number = 3;
        rows = 1;
      };
      # Night Color off for everyone, also where it was turned on by hand.
      nightLight.enable = false;
    };

    shortcuts = {
      kwin = {
        # Super+Space maximizes, Super+arrows tile to that side.
        "Window Maximize" = "Meta+Space";
        "Window Minimize" = [];
        "Window Quick Tile Top" = "Meta+Up";
        "Window Quick Tile Bottom" = "Meta+Down";
        "Window Quick Tile Left" = "Meta+Left";
        "Window Quick Tile Right" = "Meta+Right";
        # Super+Shift+arrows send the window to the screen that way; the
        # next/previous-screen defaults gave up Meta+Shift+Left/Right.
        "Window One Screen Up" = "Meta+Shift+Up";
        "Window One Screen Down" = "Meta+Shift+Down";
        "Window One Screen to the Left" = "Meta+Shift+Left";
        "Window One Screen to the Right" = "Meta+Shift+Right";
        "Window to Next Screen" = [];
        "Window to Previous Screen" = [];
        # Super alone opens the overview; the launcher moves to Super+A.
        Overview = "Meta";
        "Switch One Desktop to the Left" = [
          "Meta+Z"
          "Meta+Ctrl+Left"
        ];
        "Switch One Desktop to the Right" = [
          "Meta+X"
          "Meta+Ctrl+Right"
        ];
        # Frees Super+T for the terminal.
        "Edit Tiles" = [];
      };
      plasmashell = {
        "activate application launcher" = "Meta+A";
        "clipboard_action" = "Meta+Ctrl+X";
        "cycle-panels" = [];
        "previous activity" = "Meta+Shift+A";
      };
      # The media, volume and brightness keys keep working; the Ctrl
      # combinations are for keyboards without them.
      mediacontrol = {
        nextmedia = [
          "Media Next"
          "Ctrl+Shift+Right"
        ];
        previousmedia = [
          "Media Previous"
          "Ctrl+Shift+Left"
        ];
      };
      kmix = {
        increase_volume = [
          "Volume Up"
          "Ctrl+Shift+Up"
        ];
        decrease_volume = [
          "Volume Down"
          "Ctrl+Shift+Down"
        ];
      };
      org_kde_powerdevil = {
        "Increase Screen Brightness" = [
          "Monitor Brightness Up"
          "Ctrl+Alt+Up"
        ];
        "Decrease Screen Brightness" = [
          "Monitor Brightness Down"
          "Ctrl+Alt+Down"
        ];
      };
      # Super+T opens Ghostty for users who have it, instead of Konsole's
      # Ctrl+Alt+T.
      "services/com.mitchellh.ghostty.desktop"._launch = lib.mkIf config.homeSpec.programs.ghostty.enable "Meta+T";
      "services/org.kde.konsole.desktop"._launch = lib.mkIf config.homeSpec.programs.ghostty.enable [];
    };

    # Windows-style: Super+Shift+S snips a region, Super+Print the active
    # window; Print keeps KDE's full-screen default.
    spectacle.shortcuts = {
      captureRectangularRegion = [
        "Meta+Shift+S"
        "Meta+Shift+Print"
      ];
      captureActiveWindow = "Meta+Print";
      launchWithoutCapturing = "Ctrl+Shift+P";
    };

    panels = [
      {
        location = "bottom";
        screen = "all";
        floating = true;
        height = 50;
        widgets = lib.flatten [
          "org.kde.plasma.kickoff"
          {
            name = "org.kde.plasma.pager";
            config.General = {
              displayedText = "Number";
              showOnlyCurrentScreen = true;
              showWindowOutlines = false;
              wrapPage = true;
            };
          }
          {
            name = "org.kde.plasma.icontasks";
            config.General.launchers = lib.concatStringsSep "," launchers;
          }
          (monitor "diskusage" "Disk Usage" "org.kde.ksysguard.horizontalbars" ["disk/all/usedPercent"] {
            "disk/all/usedPercent" = "170,0,255";
          })
          (monitor "net" "Network Speed" "org.kde.ksysguard.linechart" ["network/all/download" "network/all/upload"] {
            "network/all/download" = "61,174,233";
            "network/all/upload" = "233,120,61";
          })
          (monitor "cpu" "Total CPU Use" "org.kde.ksysguard.piechart" ["cpu/all/usage"] {
            "cpu/all/usage" = "255,0,0";
          })
          (monitor "memory" "Memory Usage" "org.kde.ksysguard.piechart" ["memory/physical/used"] {
            "memory/physical/used" = "255,170,0";
          })
          (lib.optional hasSwap swapMonitor)
          "org.kde.plasma.marginsseparator"
          "org.kde.plasma.systemtray"
          "org.kde.plasma.digitalclock"
          "org.kde.plasma.showdesktop"
        ];
      }
    ];
  };
}
