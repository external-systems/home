# Which filesystems the KDE panel's disk usage monitor shows on a machine
# (drawn by users/shared/plasma.nix, for every user of the machine).
#
# Empty, the default, is KDE's "All Disks" sensor: right for a machine
# whose data is on ordinary mounted filesystems. It stays at 0% on a
# machine with a partition that holds no filesystem, such as an LVM
# physical volume (TopoLVM) or LUKS: KDE's daemon (ksystemstats) lists it
# with a size but never a used value, and the sum over all disks then has
# no value. Such a machine names its filesystems here.
#
# KDE's sensors are keyed by filesystem UUID, so disko.nix fixes the UUID
# (mkfs.btrfs --uuid) and sets this option from the same value: it
# survives a reinstall.
{lib, ...}: {
  flake.nixosModules.disk-monitor = {
    options.hostSpec.desktop.diskMonitor = lib.mkOption {
      type = lib.types.listOf (lib.types.submodule {
        options = {
          uuid = lib.mkOption {
            type = lib.types.str;
            example = "11111111-2222-4333-8444-555555555555";
            description = "The filesystem's UUID, as `lsblk -o NAME,UUID` prints it.";
          };
          label = lib.mkOption {
            type = lib.types.str;
            example = "System";
            description = "The name shown next to the bar.";
          };
          color = lib.mkOption {
            type = lib.types.str;
            default = "170,0,255";
            example = "61,174,233";
            description = "The bar's colour, as red,green,blue.";
          };
        };
      });
      default = [];
      description = ''
        Mounted filesystems the panel's disk usage monitor shows, one bar
        each. Empty shows one bar for all disks together.
      '';
    };
  };
}
