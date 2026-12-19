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

| Entry | Desktop | Odoo (instances, PostgreSQL, nginx, Mailpit) | For |
| --- | --- | --- | --- |
| default | KDE Plasma | on | everyday use |
| `kde` | KDE Plasma | off | desktop and builds with the memory Odoo would use |
| `server` | none (text console, SSH) | on | a headless server |

Pick one in the boot menu; a deploy switches to the default. Everything
else (users, Docker, Tailscale, Wi-Fi, the remote-builder client) is the
same in all three, including zram swap (zstd, up to half the RAM),
which turns memory pressure into slowdowns instead of killed processes.
Odoo's data stays on disk while `kde` runs. To switch
without a reboot (`server` ends the desktop session):

```sh
sudo /run/current-system/specialisation/kde/bin/switch-to-configuration test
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
`@postgresql` (Odoo's databases), `@docker`, `@containers` (rootful
Podman), `@rancher` (k3s) and `@kubelet`. Each kind of data has its
own subvolume, so a root snapshot or rollback leaves the others alone.
Kubernetes volumes are thin LVs in `pool0`, each with its own ext4 or
xfs, so they can be snapshotted, restored and cloned; LVM's `thin_check`
(`services.lvm.boot.thin`) and dmeventd are on for the pool. A
monthly scrub checks every block's checksum. `/var/lib/postgresql` is
no-CoW (`chattr +C`, set at boot): no fragmentation from PostgreSQL's
in-place writes, at the cost of btrfs checksums and compression there
(PostgreSQL 18's own page checksums stay on). k3s's etcd directory
(`/var/lib/rancher/k3s/server/db`) is no-CoW too, made before k3s first
starts. Changing this layout means
wiping and reinstalling the machine.

## What is loaded

- **From the tags:** KDE Plasma, the desktop apps, 1Password, the
  remote-builder client (`pc`); Docker, nix-ld and the dev apps (`dev`).
- **From the users:** both get AI coding agents with every skill
  (netsa: Claude Code, pi, kimi, opencode; matt: Claude Code and pi),
  the headroom proxy, Docker, VSCodium and Ghostty.
- **Only here:**
    - **Odoo test instances** (`hostSpec.services.odoo`): throwaway Odoo 19
      and 20 databases for testing (`demo19`, `blank19`, `demo20`,
      `blank20`: demo data or empty), never production, reset in seconds and
      snapshotted on demand, mail caught by Mailpit. Which instances
      exist, and whether they are on the home LAN for a Windows laptop,
      is in `configuration.nix`; how to use them is in the modules docs:
      [Odoo](https://modules.external.systems/odoo.html) and
      [reaching Odoo from other machines](https://modules.external.systems/odoo-access.html).
      Login: `admin` / `clan vars get beelink odoo-passwords/admin-password`.
    - A 128 MiB socket buffer ceiling (network tuning).
