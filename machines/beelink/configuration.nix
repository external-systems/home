{lib, ...}: {
  # Large hardware on fast, long paths: generous socket buffer ceiling
  # (module default 32 MiB).
  hostSpec.networking.optimization.bufferMax = 134217728; # 128 MiB

  # Compressed swap in RAM (zstd, up to half of it) for every boot entry:
  # the desktop and large Nix evaluations together can exceed 20 GiB, and
  # without swap the kernel kills a process instead of slowing down. High
  # swappiness suits zram. zram's priority (5) is above the disk swap
  # partition's (-2, disko.nix), so the disk only takes what zram cannot
  # hold.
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

  # k3s's embedded etcd (clanServices k3s, cluster-init) fsyncs its WAL
  # on every write: on btrfs copy-on-write that fragments its files and
  # slows every commit. No-CoW (+C), set before k3s first starts, is
  # inherited by its database and WAL, which lose btrfs checksums; the WAL
  # keeps its own CRCs. Databases in the cluster need nothing here: their
  # volumes are LVs of the k8s VG, outside btrfs.
  systemd.tmpfiles.settings.nodatacow."/var/lib/rancher/k3s/server/db" = {
    d.mode = "0700";
    h.argument = "+C";
  };

  # The k8s VG's thin pool (disko.nix): LVM activates a thin pool only
  # with thin_check, which NixOS puts in lvm.conf through boot.thin (the
  # initrd part is unused: root is btrfs). dmeventd watches the pool and
  # logs a warning as it fills.
  services.lvm = {
    boot.thin.enable = true;
    dmeventd.enable = true;
  };

  # The default boot entry is the KDE desktop. The other one, picked in the
  # boot menu, is headless: no KDE, no login screen, a text console; every
  # other service as in the default entry. Wi-Fi stays (the networking
  # shim's NetworkManager). To switch a running system:
  # `sudo /run/current-system/specialisation/server/bin/switch-to-configuration test`
  # (`switch-to-configuration test` of /run/booted-system goes back).
  specialisation.server.configuration.hostSpec.services = {
    kde.enable = lib.mkForce false;
    wayland.enable = lib.mkForce false;
  };
}
