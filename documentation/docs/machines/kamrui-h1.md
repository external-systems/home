# kamrui-h1

The **gaming and developer desktop** for **netsa and wife**: a KAMRUI
mini PC (AMD Ryzen 7 6800H, 32 GiB, Radeon graphics) on Wi-Fi. A KDE
desktop several people share. The default boot entry is plain KDE (the
machine's own kernel, no Steam); the **steam** boot entry adds jovian and
Steam in each person's own session.

| | |
| --- | --- |
| Tags | `pc` `dev` `gaming` `netsa` `wife` |
| Users | netsa (full developer profile), wife (desktop) |
| Network | Wi-Fi through NetworkManager (networking shim, `wifi` mode) |
| Config | `machines/kamrui-h1/configuration.nix`, gaming settings in `inventory.nix` |

## What is loaded

- **From the tags:** KDE Plasma, the desktop apps, 1Password, the
  remote-builder client (`pc`); Docker, nix-ld and the dev apps (`dev`);
  the boot entries (`gaming`).
- **Boot entries, as set for this machine** (`inventory.nix`,
  `tags.roles.gaming.machines.kamrui-h1`):
    - default (`defaultEntry = "plain"`): KDE on the machine's own
      kernel, no Steam; zram and the Performance power profile at boot.
    - **steam** (pick it in the boot menu): jovian (Valve kernel,
      `scx_lavd`, ntsync) and Steam, which everyone plays from their own
      KDE session.
    - No Gaming Mode entry (`gamingEntry = false`) and no developer entry
      (`developerEntry = false`; a Kubernetes entry comes later).
  Per-game settings for every user: Overwatch on GE-Proton with
  `gamemoderun` and a 10 GB per-game shader cache, Risk of Rain 2 on
  GE-Proton.
- **Steam sharing** (`gaming` tag; the steam entry): each user has a Steam library of
  their own, here on one btrfs filesystem; `sudo steam-copy-game`
  copies a game (and its shader cache) to another user as a reflink
  copy, and shader caches are synced between users.
- **Only here:**
    - btrfs deduplication with bees on the root filesystem
      (`hostSpec.system.btrfsDedup`), so identical game data is stored
      once whoever owns it.
    - Realtek rtw89 Wi-Fi quirks (power save and PCIe ASPM off) against
      latency spikes.
    - A 128 MiB socket buffer ceiling (network tuning).
- **From the users:** netsa's full developer set (AI coding agents,
  Docker, VSCodium, Ghostty, ...); wife's desktop profile.
