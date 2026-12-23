{inputs, ...}: {
  nix.settings.allowed-users = ["wife"];
  users.users.wife = {
    isNormalUser = true;
    home = "/home/wife";
    description = "wife";
    extraGroups = [
      "wheel"
      "docker"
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
  home-manager.users.wife = {...}: {
    imports = [
      inputs.modules.homeModules.default
      ../shared/plasma.nix
    ];
    config = {
      # homeSpec options
      homeSpec = {
        xdg.enable = true;
        programs = {
          plasma-manager.enable = true;
          firefox.enable = true;
          media.enable = true;
        };
      };

      # wife's own pinned apps, after everyone's (users/shared/plasma.nix);
      # the browser first, next to Zen.
      shared.plasma.launchers = [
        "applications:firefox.desktop"
        "applications:discord.desktop"
        "applications:spotify.desktop"
        "applications:org.prismlauncher.PrismLauncher.desktop"
      ];

      # # Home Options
      # home.packages = with pkgs; [
      # ];
    };
  };
}
