# beelink

A **shared developer mini PC** for **matt and netsa**: a Beelink SER
(AMD Ryzen 7 6800U, 20 GiB, Radeon graphics) on Wi-Fi.

| | |
| --- | --- |
| Tags | `pc` `dev` `netsa` `matt` |
| Users | netsa (full developer profile), matt (netsa-lite) |
| Network | Wi-Fi through NetworkManager (networking shim, `wifi` mode) |
| Disk | 512 GB NVMe: 2G ESP, 16G swap, 250G LVM (Kubernetes volumes), btrfs (`zstd:3`) |
| Config | `machines/beelink/configuration.nix` |

## Boot entries

| Entry | Desktop | For |
| --- | --- | --- |
| default | KDE Plasma | everyday use |
| `server` | none (text console, SSH) | a headless server |

Pick one in the boot menu; a deploy switches to the default. Everything
else (users, Docker, Tailscale, Wi-Fi, the remote-builder client) is the
same in both, including zram swap (zstd, up to half the RAM),
which turns memory pressure into slowdowns instead of killed processes.
To switch without a reboot (`server` ends the desktop session):

```sh
sudo /run/current-system/specialisation/server/bin/switch-to-configuration test
sudo /run/booted-system/bin/switch-to-configuration test   # back to the boot entry
```

## Disk

One 512 GB NVMe (`machines/beelink/disko.nix`):

| Partition | Size | Holds |
| --- | --- | --- |
| BIOS boot + ESP | 1M + 2G | grub, kernels and initrds (`/boot`) |
| swap | 16G | disk swap behind zram, used only when zram is full |
| k8s | 250G | LVM volume group `k8s` with thin pool `pool0` (95% of it): Kubernetes volumes through TopoLVM |
| root | rest | btrfs, label `root`, `compress=zstd:3,noatime` |

btrfs subvolumes: `@root` (`/`), `@nix`, `@home`, `@log` (`/var/log`),
`@docker`, `@containers` (rootful Podman), `@rancher` (k3s) and
`@kubelet`. Each kind of data has its
own subvolume, so a root snapshot or rollback leaves the others alone.
Kubernetes volumes are thin LVs in `pool0`, each with its own ext4 or
xfs, so they can be snapshotted, restored and cloned; LVM's `thin_check`
(`services.lvm.boot.thin`) and dmeventd are on for the pool. A
monthly scrub checks every block's checksum. k3s's etcd directory
(`/var/lib/rancher/k3s/server/db`) is no-CoW (`chattr +C`), made before
k3s first starts: no fragmentation from its constant small writes, at
the cost of btrfs checksums there (its log keeps its own). Databases in
Kubernetes need no such rule: their volumes are outside btrfs. Changing
this layout means wiping and reinstalling the machine.

## What is loaded

- **From the tags:** KDE Plasma, the desktop apps, 1Password, the
  remote-builder client (`pc`); Docker, nix-ld and the dev apps (`dev`).
- **From the users:** both get AI coding agents with every skill
  (netsa: Claude Code, pi, kimi, opencode; matt: Claude Code and pi),
  the headroom proxy, Docker, VSCodium and Ghostty.
- **Only here:**
    - The panel's disk monitor shows the btrfs filesystem only
      (`hostSpec.desktop.diskMonitor`, set in `disko.nix`): KDE cannot
      read the Kubernetes LVM pool. `sudo lvs k8s` shows how full that is
      (`Data%`).
    - A 128 MiB socket buffer ceiling (network tuning).
