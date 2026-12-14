_: {
  # Compressed RAM swap first (16 GiB RAM, big nix builds and Docker):
  # zram's default priority (5) is above the Optane swap partition's
  # (-2), so the Optane drive only takes what zram cannot hold.
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  # Intel thermal daemon: keeps the 11th-gen Core inside its thermal
  # limits without the hard firmware throttling a thin 2-in-1 hits under
  # long builds. power-profiles-daemon (KDE's slider) stays in charge of
  # the power profile.
  services.thermald.enable = true;

  # btrfs checksums every block: a monthly scrub finds silent corruption
  # on the QLC drive while the data can still be restored.
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = ["/"];
  };
}
