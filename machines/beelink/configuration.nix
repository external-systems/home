{
  lib,
  pkgs,
  secrets,
  ...
}: let
  wifi = secrets.hosts.beelink.links.wifi;
  lan = secrets.networks.${wifi.network};
in {
  # Large hardware on fast, long paths: generous socket buffer ceiling
  # (module default 32 MiB).
  hostSpec = {
    networking.optimization.bufferMax = 134217728; # 128 MiB
    # Odoo instances for testing, on this machine and the home LAN (not
    # the internet), each Odoo version with demo data (demo19, demo20) and
    # an empty database (blank19, blank20): https://<name>.odoo.localhost
    # and https://<name>.odoo.beelink.home.arpa.
    # Mail they send: https://mail.odoo.localhost (Mailpit).
    # LAN clients (a Windows laptop): http://<beelink's IP>/hosts.txt into the
    # hosts file, http://<beelink's IP>/ca.crt trusted once.
    # Login: admin / `clan vars get beelink odoo-passwords/admin-password`.
    # Reset one (seconds): `sudo odoo-reset demo20`; save a state:
    # `sudo odoo-snapshot save demo20 TAG`.
    services.odoo = {
      enable = true;
      lan = {
        # Whatever address DHCP gives the Wi-Fi; the home LAN may connect
        # (IPv4 and IPv6), nothing else.
        interfaces = [wifi.interface];
        allowedClients = [lan.ipv4.cidr lan.ipv6.cidr];
      };
      instances = {
        demo19 = {
          package = pkgs.odoo19;
          expose.lan = true;
        };
        blank19 = {
          package = pkgs.odoo19;
          demoData = false;
          expose.lan = true;
        };
        demo20 = {
          package = pkgs.odoo20;
          expose.lan = true;
        };
        blank20 = {
          package = pkgs.odoo20;
          demoData = false;
          expose.lan = true;
        };
      };
    };
  };

  # Compressed swap in RAM (zstd, up to half of it) for every boot entry:
  # Odoo, the desktop and large Nix evaluations together can exceed
  # 20 GiB, and without swap the kernel kills a process instead of
  # slowing down. High swappiness suits zram. zram's priority (5) is
  # above the disk swap partition's (-2, disko.nix), so the disk only
  # takes what zram cannot hold.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };
  boot.kernel.sysctl."vm.swappiness" = 180;

  # btrfs checksums every block: a monthly scrub finds silent corruption
  # while the data can still be restored.
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = ["/"];
  };

  # PostgreSQL rewrites 8K pages in place and fsyncs often: on btrfs
  # copy-on-write that fragments its files and slows every commit.
  # No-CoW (+C) on the @postgresql subvolume's top directory, set at
  # boot before PostgreSQL creates its data directory, is inherited by
  # every file made under it. Those files lose btrfs checksums and
  # compression; PostgreSQL 18's own page checksums (on by default)
  # still catch corruption. Files that already exist keep CoW.
  # k3s's embedded etcd (clanServices k3s, cluster-init) fsyncs its WAL
  # on every write: the same no-CoW, made before k3s first starts so its
  # database and WAL inherit it. The WAL keeps its own CRCs.
  systemd.tmpfiles.settings.nodatacow = {
    "/var/lib/postgresql".h.argument = "+C";
    "/var/lib/rancher/k3s/server/db" = {
      d.mode = "0700";
      h.argument = "+C";
    };
  };

  # The k8s VG's thin pool (disko.nix): LVM activates a thin pool only
  # with thin_check, which NixOS puts in lvm.conf through boot.thin (the
  # initrd part is unused: root is btrfs). dmeventd watches the pool and
  # logs a warning as it fills.
  services.lvm = {
    boot.thin.enable = true;
    dmeventd.enable = true;
  };

  # Boot entries besides the default (KDE and Odoo, as configured above);
  # pick one in the boot menu, or switch a running system with
  # `sudo /run/current-system/specialisation/<name>/bin/switch-to-configuration test`
  # (from the default entry; `switch-to-configuration test` of
  # /run/booted-system goes back).
  specialisation = {
    # The desktop without Odoo: no instances, PostgreSQL, nginx or
    # Mailpit, to keep memory for desktop and build work. Odoo's data
    # stays on disk for the next default or server boot.
    kde.configuration.hostSpec.services.odoo.enable = lib.mkForce false;
    # Headless: no KDE, no login screen, a text console; Odoo and every
    # other service as in the default entry. Wi-Fi stays (the networking
    # shim's NetworkManager).
    server.configuration.hostSpec.services = {
      kde.enable = lib.mkForce false;
      wayland.enable = lib.mkForce false;
    };
  };
}
