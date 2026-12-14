# ghost

**netsa's developer laptop**: a Dell Inspiron 7506 2-in-1 (Intel Core
i7-1165G7, 16 GiB, Intel Iris Xe graphics). It runs on Wi-Fi, or on
wired LAN through a USB-C Ethernet dongle (ASIX AX88179B).

| | |
| --- | --- |
| Tags | `pc` `dev` `netsa` |
| Users | netsa (full developer profile) |
| Network | NetworkManager (networking shim, `wifi` mode): Wi-Fi and the USB-C Ethernet dongle |
| Disks | Intel Optane Memory H20: 512 GB QLC drive (btrfs) and 32 GB Optane drive (swap) |
| Config | `configuration.nix`: zram, thermald, btrfs scrub |

## Disks

`disko.nix` sets up the Optane H20 module, which shows up as two NVMe
drives:

- **512 GB QLC drive:** a 1 GiB ESP and one btrfs filesystem (label
  `root`) with the `@root`, `@nix` and `@home` subvolumes, all
  `compress=zstd:3,noatime`. Compression means less is written to the
  QLC flash, which slows down once its cache fills.
- **32 GB Optane drive:** swap. It sits behind zram, so it only takes
  what compressed RAM cannot hold.

Changing `disko.nix` means a wipe and a reinstall (`clan machines
install`).

## What is loaded

- **From the tags:** KDE Plasma, the desktop apps, 1Password, the
  remote-builder client (`pc`); Docker, nix-ld and the dev apps (`dev`).
- **From the user:** netsa's full developer set: AI coding agents with
  every skill, the headroom proxy, Docker, VSCodium, Ghostty, git with a
  clan-generated signing key, the Storage Box mount.
- **Only here (`configuration.nix`):** zram swap (50% of RAM) ahead of
  the Optane swap, thermald for the Intel CPU, and a monthly btrfs
  scrub. The Intel GPU, Wi-Fi and Bluetooth set themselves up from
  `facter.json`.
- **In firmware:** the battery stops charging at 80% and starts again
  at 75% (Dell BIOS setting; the kernel shows it in
  `/sys/class/power_supply/BAT0`).
