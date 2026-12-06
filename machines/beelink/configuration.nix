{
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
}
