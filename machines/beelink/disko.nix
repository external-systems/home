let
  # btrfs applies compress and most other mount options to the whole
  # filesystem (the first mount wins), so every subvolume gets the same
  # ones. zstd:3 shrinks /nix (most of the disk) a lot at little CPU
  # cost on the Ryzen 7 6800U, and writes less to the drive.
  mountOptions = [
    "compress=zstd:3"
    "noatime"
  ];
in {
  # 512 GB NVMe, 20 GiB RAM. Subvolumes split data by lifecycle: the
  # rebuildable store, users' files, logs and service state each get
  # their own, so a future root snapshot or rollback leaves them alone.
  disko.devices.disk.main = {
    device = "/dev/disk/by-id/nvme-512GB_SSD_MQ22W02008419";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        boot = {
          size = "1M";
          type = "EF02";
          priority = 1;
        };
        # grub copies each distinct kernel and initrd here: the old 16G
        # ESP held 409 MB with three boot entries per generation.
        ESP = {
          type = "EF00";
          size = "2G";
          priority = 2;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = ["umask=0077"];
          };
        };
        # Disk swap behind zram (configuration.nix).
        swap = {
          size = "16G";
          priority = 3;
          content = {
            type = "swap";
            discardPolicy = "both";
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [
              "--force"
              "--label root"
            ];
            subvolumes = {
              "@root" = {
                mountpoint = "/";
                inherit mountOptions;
              };
              "@nix" = {
                mountpoint = "/nix";
                inherit mountOptions;
              };
              "@home" = {
                mountpoint = "/home";
                inherit mountOptions;
              };
              "@log" = {
                mountpoint = "/var/log";
                inherit mountOptions;
              };
              # Odoo's test databases, reset copies and snapshots: churn
              # that never belongs in a root snapshot.
              "@postgresql" = {
                mountpoint = "/var/lib/postgresql";
                inherit mountOptions;
              };
              # Container images and layers, all rebuildable: Docker and
              # rootful Podman (rootless Podman lives in @home).
              "@docker" = {
                mountpoint = "/var/lib/docker";
                inherit mountOptions;
              };
              "@containers" = {
                mountpoint = "/var/lib/containers";
                inherit mountOptions;
              };
              # k3s: its containerd images, server database and agent
              # state, and the kubelet's pod volumes.
              "@rancher" = {
                mountpoint = "/var/lib/rancher";
                inherit mountOptions;
              };
              "@kubelet" = {
                mountpoint = "/var/lib/kubelet";
                inherit mountOptions;
              };
            };
          };
        };
      };
    };
  };
}
