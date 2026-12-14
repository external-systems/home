{
  # Intel Optane Memory H20: one M.2 module that shows up as two NVMe
  # drives, a 512 GB QLC drive (main) and a 32 GB Optane drive (swap).
  disko.devices.disk = {
    main = {
      device = "/dev/disk/by-id/nvme-eui.5cd2e47911b0139e";
      type = "disk";
      content = {
        type = "gpt";
        partitions = {
          boot = {
            size = "1M";
            type = "EF02";
            priority = 1;
          };
          ESP = {
            type = "EF00";
            size = "1G";
            priority = 2;
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = ["umask=0077"];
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
              # zstd:3 writes less to the QLC drive (slow once its SLC
              # cache fills, limited write endurance) at little CPU cost
              # on the i7-1165G7; higher levels slow down large writes.
              subvolumes = {
                "@root" = {
                  mountpoint = "/";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
                "@nix" = {
                  mountpoint = "/nix";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
                "@home" = {
                  mountpoint = "/home";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
              };
            };
          };
        };
      };
    };
    # Optane has low latency and high write endurance: a good fit for
    # swap, behind zram (configuration.nix).
    swap = {
      device = "/dev/disk/by-id/nvme-eui.5cd2e475228a0100";
      type = "disk";
      content = {
        type = "gpt";
        partitions.swap = {
          size = "100%";
          content = {
            type = "swap";
            discardPolicy = "both";
            mountOptions = ["nofail"];
          };
        };
      };
    };
  };
}
