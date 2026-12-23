let
  # btrfs applies compress and most other mount options to the whole
  # filesystem (the first mount wins), so every subvolume gets the same
  # ones. zstd:3 shrinks /nix (most of the disk) a lot at little CPU
  # cost on the Ryzen 7 6800U, and writes less to the drive.
  mountOptions = [
    "compress=zstd:3"
    "noatime"
  ];
  # The btrfs filesystem's UUID, fixed so the panel's disk monitor (keyed
  # by UUID) still finds it after a reinstall.
  rootUuid = "b263d52b-8954-4a81-8004-35604d34c0a2";
in {
  # Only btrfs: KDE cannot read the usage of the k8s LVM partition, which
  # also breaks its "all disks" sum (flake-parts/nixosModules/disk-monitor.nix).
  # `sudo lvs k8s` shows how full the Kubernetes pool is.
  hostSpec.desktop.diskMonitor = [
    {
      uuid = rootUuid;
      label = "System";
    }
  ];

  # 512 GB NVMe, 20 GiB RAM: 250G of LVM for Kubernetes volumes, the
  # rest (about 209G) btrfs for the host. Subvolumes split host data by
  # lifecycle: the rebuildable store, users' files, logs and service
  # state each get their own, so a future root snapshot or rollback
  # leaves them alone.
  disko.devices = {
    lvm_vg.k8s = {
      type = "lvm_vg";
      # TopoLVM's thin device class (k3s): each PVC a thin LV in pool0, so
      # volumes can be snapshotted, restored and cloned in seconds. 95%
      # leaves free extents in the VG for the pool's metadata to grow.
      lvs.pool0 = {
        size = "95%";
        lvm_type = "thin-pool";
      };
    };
    disk.main = {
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
          # Kubernetes volumes (TopoLVM), outside btrfs: each a real block
          # device with its own ext4 or xfs, like a cloud volume.
          k8s = {
            size = "250G";
            priority = 4;
            content = {
              type = "lvm_pv";
              vg = "k8s";
            };
          };
          root = {
            size = "100%";
            content = {
              type = "btrfs";
              extraArgs = [
                "--force"
                "--label root"
                "--uuid ${rootUuid}"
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
  };
}
