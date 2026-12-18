# euc-hel-0

The fleet's **remote builder and CI build box**: a Hetzner Robot bare
metal server in Helsinki (Intel Xeon W-2295, 128 GiB, 2x NVMe in RAID1,
2x SATA SSD in a ZFS mirror). Formerly borg's `helsinki-manager-1`,
reinstalled into this clan.

| | |
| --- | --- |
| Tags | `server` |
| Users | root only |
| Network | public uplink, static addresses from the values flake (networking shim, `static` mode) |
| Config | `machines/euc-hel-0/configuration.nix`, `machines/euc-hel-0/disko.nix` |

## What is loaded

- **From the tag:** a headless server (`server`): no desktop or
  graphics, the common base (clan, nix daemon, OpenSSH, network tuning).
- **The remote builder** (external-systems/clanServices `remote-builder`,
  server role): every `pc` builds here (x86_64 and emulated aarch64,
  KVM for NixOS VM tests, 16 jobs). Details:
  [Remote builder (euc-hel-0)](../fleet/remote-builder.md).
- **Headscale** (external-systems/clanServices `headscale`, server role):
  the fleet's tailnet at `hs.<org>`, behind nginx (loopback port 8085;
  STUN on 3478/udp stays direct). euc-hel-0 is also its first client, tagged `tag:cache`,
  with a key it makes itself. GitHub runners join with an ephemeral
  `tag:ci` key and reach the attic port only.
- **attic** (clanServices `attic`, server role): the org's Nix binary
  cache for CI, on port 8080 of `tailscale0` only
  (`http://euc-hel-0.tail.<org>:8080`, caches `public` and `private`,
  objects collected after 30 days). Details:
  [Tailnet and binary cache](../fleet/tailnet-cache.md).
- **nginx** owns ports 80 and 443 for every public site here, each
  with its own Let's Encrypt certificate (HTTP-01). Headscale's
  per-source rate limit on 443 covers all of them.
- **MDMesh** (external-systems/modules `hostSpec.services.mdmesh`): a
  test and demo instance of the Android device manager at
  `https://mdmesh.<org>`. It runs as containers behind nginx, with no
  backups. The first admin password is in
  `/var/lib/mdmesh/admin-password`, and `mdmesh-reset --yes` starts over.
  nginx also serves the external-systems/android-apk demo APK from the
  Nix store at `https://mdmesh.<org>/apks/android-apk-demo.apk`, with its
  SHA-256 in `android-apk-demo.apk.sha256`, for the console's **Use a
  link**. A new APK reaches it with `nix flake update android-apk` and a
  deploy.
- **Only here:**
    - Storage: the root on a thin LVM volume over NVMe RAID1 (array
      events to the journal), and the SATA ZFS mirror `zbulk` (monthly
      scrub, ARC capped at 16 GiB), meant for OpenEBS ZFS LocalPV.
    - A 256 MiB socket buffer ceiling (network tuning).
