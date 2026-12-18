# Tailnet and binary cache (euc-hel-0)

euc-hel-0 runs the fleet's Headscale and the org's Nix binary cache
(attic). The cache exists to cut GitHub Actions time: CI pulls what it
built before, and only merge-queue runs push. It is reached over the
tailnet only. `<org>` below is the org's zone, `secrets.domains.org`.
Contracts: external-systems/clanServices
`specs/headscale.md` (D102, D121, D124 to D126) and `specs/attic.md`
(D122, D127); CI:
external-systems/pkgs `documentation/docs/ci.md`.

| | |
| --- | --- |
| Headscale | `https://hs.<org>`: TLS from its own Let's Encrypt client (TLS-ALPN-01 on 443), DERP relay, STUN on 3478/udp |
| MagicDNS | `<machine>.tail.<org>` |
| attic | `http://euc-hel-0.tail.<org>:8080`, on `tailscale0` only; caches `public`, `private` (CI's) and `dev` (the dev machines') |
| Who reaches the cache | tailnet users and tagged nodes; CI runners (`tag:ci`) and infrastructure's test machines (`tag:infra-test`) reach port 8080 of `tag:cache` and nothing else |
| Phones | MDMesh-managed Android phones, tagged `tag:phone`: they reach no node; tailnet users reach them |

## Bring-up

1. **DNS** (Cloudflare, DNS only, never proxied): `hs.<org>` A and
   AAAA to euc-hel-0's public addresses (`secrets.hosts.euc-hel-0`).
2. **Firewall:** the host firewall opens 443/tcp, 3478/udp and
   41641/udp (Tailscale direct paths). The Robot firewall lets all
   inbound traffic through; if it is ever narrowed, keep those three.
3. **Vars** (this PR's branch, needs the age key from 1Password):
   `clan vars generate euc-hel-0`, push, merge.
4. **Deploy** from `main`: `clan machines update euc-hel-0`. Headscale
   gets its certificate on first start; euc-hel-0 joins its own tailnet
   tagged `tag:cache`; attic creates its caches with the var keys.
5. **CI key:** on euc-hel-0,
   `headscale users list` (the `tailnet` user's id), then
   `headscale preauthkeys create --reusable --ephemeral --tags tag:ci --expiration 2160h --user <id>`.
   Keep it in 1Password and set it as the org secret
   `HEADSCALE_CI_AUTHKEY`.
6. **CI tokens and keys** (pkgs `ci.md` has the full table):
    - org variables `HEADSCALE_URL` (`https://hs.<org>`), `ATTIC_URL`
      (`http://euc-hel-0.tail.<org>:8080`), `ATTIC_PUBLIC_KEYS`
      (`clan vars get euc-hel-0 attic-cache-public-key/key.pub` and
      `.../attic-cache-private-key/key.pub`, space-separated);
    - org secret `ATTIC_PULL_TOKEN` (private repos):
      `clan vars get euc-hel-0 attic-cache-tokens/pull-private`;
    - each repo's `cache-push` environment secret `ATTIC_PUSH_TOKEN`:
      `ci-public` for public repos without private inputs, `ci-private`
      for the others.
7. **PCs join** (every machine tagged `pc` is a `client` in `tailnet`
   and `cache`). Two shared vars, set once on a branch (1Password):
    - `headscale-tailnet-authkey/authkey`: a reusable key of the
      `tailnet` user, from euc-hel-0:
      `headscale preauthkeys create --reusable --expiration 8760h --user 1`;
    - `attic-cache-pull/token`:
      `clan vars get euc-hel-0 attic-cache-tokens/pull-private`.

   Set each with `clan vars set <pc> <generator>/<file>` (stdin), then
   `clan vars generate <m>` for every PC and euc-hel-0 so each can
   decrypt them. euc-hel-0 is a `cache` client too: remote builds
   substitute what CI already built.
   Deploy the PCs. Split DNS (`overrideLocalDns = false`): only
   `tail.<org>` goes to MagicDNS; LAN names keep working. A PC has one
   tailscaled: the Headscale tailnet replaces any other Tailscale login
   on it.

8. **The dev cache** (D127): the PCs push with the shared var
   `attic-cache-push/token`, set once from
   `clan vars get euc-hel-0 attic-cache-tokens/dev` like step 7.
   euc-hel-0 mints its own token (`attic-cache-self-token`).
9. **infrastructure's machines** (D126): a reusable, ephemeral key
   tagged `tag:infra-test`
   (`headscale preauthkeys create --reusable --ephemeral --tags tag:infra-test --expiration 2160h --user 1`),
   kept in 1Password `infrastructure-test`, item `headscale-authkey`,
   field `credential`. Their clan runs a client-only `headscale`
   instance (`loginServer = "https://hs.<org>"`). Offline for 30 min,
   such a node is deleted; it joins again at its next boot.
10. **Phones**: a reusable key tagged `tag:phone`, not ephemeral (a
    phone is often offline), made on euc-hel-0 straight into 1Password
    `Personal`, item `headscale-phone-authkey`, field `credential`:
    `headscale preauthkeys create --reusable --tags tag:phone --expiration 2160h --user 1`.
    On the phone: Tailscale app → ⋮ → **Use custom coordination
    server** → `https://hs.<org>` → **Use an auth key**, paste it, then
    tap **Connect** (not Log in). A `tag:phone` node reaches no other
    node (`restrictedTags` in `inventory.nix`); the tailnet users reach
    it. A new key every 90 days; joined phones stay joined.

## Who pushes

| Cache | Who pushes | Who reads |
| --- | --- | --- |
| `public`, `private` | CI only: merge-queue runs that ran the check, and `main`'s `cache-fill` when the queue reused a PR check (pkgs `ci.md`) | CI, the PCs, euc-hel-0 |
| `dev` | the PCs and euc-hel-0 (`attic-cache-watch-store`: every new store path) | the PCs and euc-hel-0, never CI |

- What euc-hel-0 builds for one PC lands in `dev`, so the next PC
  substitutes it, even after euc-hel-0 collects its store.
- Paths that came from cache.nixos.org, `public` or `private` are not
  pushed again (`upstreamKeyNames`).
- CI never reads `dev`, and no CI token can: euc-hel-0 is a trusted
  remote builder, so any PC (or an agent on one) can put any path into
  its store. attic trusts what a push token sends (Nix cannot check an
  input-addressed path against its derivation); if CI read `dev`, one
  bad path could turn a check green. The flow is one way: dev machines
  read what CI pushed, CI never reads what they pushed.

## Headscale on the internet

No proxy: Headscale serves its own TLS on 443 and STUN on 3478/udp. The
admin API and metrics listen on localhost only, joining needs a
pre-auth key, and the DERP relay serves only the tailnet's nodes. The
firewall drops per-source floods (clanServices D124): new connections to
443 over 30/min (burst 60) and STUN over 20/s (burst 100), per IPv4
address or IPv6 /64. It works with nftables (an own table before the
NixOS firewall) and iptables (`hashlimit`, euc-hel-0 today). Joined nodes hold one connection and never hit it.

## Operating

- Deploy euc-hel-0 with `clan machines update euc-hel-0 --upload-inputs`
  (it builds on itself and cannot fetch the private `secrets` input).
- PCs with a graphical desktop show the Tailscale tray; whoever logs in
  becomes the Tailscale operator and can connect or switch from the
  tray. This comes from the clanServices `headscale` client (D125), not
  from modules.
- Push to `dev`: `systemctl status attic-cache-watch-store` (on a PC or
  euc-hel-0); it retries every 30 s while the tailnet is down.
- Nodes: `headscale nodes list`. CI runners are ephemeral and leave by
  themselves.
- Cache: `systemctl status atticd attic-cache-caches`; data in
  `/var/lib/atticd` (the NVMe root). Objects unused for 30 days are
  collected every 12 hours.
- A PC's cache: `nix config show substituters` lists the three attic
  caches; Nix falls back to cache.nixos.org after 5 s when the tailnet
  is down.
- The PCs' key expires after a year: make a new one and
  `clan vars set <pc> headscale-tailnet-authkey/authkey` on a branch
  (joined PCs stay joined).
- Tokens expire after a year: `clan vars generate euc-hel-0 --regenerate --generator attic-cache-tokens`
  on a branch, then hand them out again.
