# Tailnet and binary cache (euc-hel-0)

euc-hel-0 runs the fleet's Headscale and the org's Nix binary cache
(attic). The cache serves the fleet: the dev machines push what they
build to `dev` and every machine substitutes it, so a local `check`
one machine ran is a cache hit for the next. GitHub Actions no longer
uses it (it runs no check since 2026-12-21). It is reached over the
tailnet only. `<org>` below is the org's zone, `secrets.domains.org`.
Contracts: external-systems/clanServices
`specs/headscale.md` (D102, D121, D124 to D126) and `specs/attic.md`
(D122, D127); CI:
external-systems/pkgs `documentation/docs/ci.md`.

| | |
| --- | --- |
| Headscale | `https://hs.<org>`: TLS from euc-hel-0's Traefik (the `ingress` instance `front`; Let's Encrypt, HTTP-01), DERP relay, STUN on 3478/udp |
| MagicDNS | `<machine>.tail.<org>` |
| attic | `http://euc-hel-0.tail.<org>:8080`, on `tailscale0` only; one cache, `dev` (what the dev machines build) |
| Who reaches the cache | tailnet users and tagged nodes; infrastructure's test machines (`tag:infra-test`) reach port 8080 of `tag:cache` and nothing else |
| Phones | Android phones, tagged `tag:phone`: they reach no node; tailnet users reach them |

## Bring-up

1. **DNS** (Cloudflare, DNS only, never proxied): `hs.<org>` A and
   AAAA to euc-hel-0's public addresses (`secrets.hosts.euc-hel-0`).
2. **Firewall:** the host firewall opens 80/tcp and 443/tcp (Traefik),
   3478/udp and 41641/udp (Tailscale direct paths). The Robot firewall lets all
   inbound traffic through; if it is ever narrowed, keep those four.
3. **Vars** (this PR's branch, needs the age key from 1Password):
   `clan vars generate euc-hel-0`, push, merge.
4. **Deploy** from `main`: `clan machines update euc-hel-0`. Headscale
   gets its certificate on first start; euc-hel-0 joins its own tailnet
   tagged `tag:cache`; attic creates its caches with the var keys.
5. **CI: nothing.** GitHub Actions does not join the tailnet or read
   the cache: the CI tag is off (`ci.enable = false`), and the caches
   `public` and `private` with their tokens were removed on
   2026-12-21, with the org variables, secrets and `cache-push`
   environments on GitHub.
7. **PCs join** (every machine tagged `pc` is a `client` in `tailnet`
   and `cache`). One shared var, set once on a branch (1Password):
    - `headscale-tailnet-authkey/authkey`: a reusable key of the
      `tailnet` user, from euc-hel-0:
      `headscale auth keys create tailnet --reusable --expiry 8760h`.

   Set it with `clan vars set <pc> <generator>/<file>` (stdin), then
   `clan vars generate <m>` for every PC and euc-hel-0 so each can
   decrypt it. euc-hel-0 is a `cache` client too: remote builds
   substitute what the dev machines already built.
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
   (`headscale auth keys create tag:infra-test --reusable --ephemeral --expiry 2160h`),
   kept in 1Password `infrastructure-test`, item `headscale-authkey`,
   field `credential`. Their clan runs a client-only `headscale`
   instance (`loginServer = "https://hs.<org>"`). Offline for 30 min,
   such a node is deleted; it joins again at its next boot.
10. **Phones**: a reusable key tagged `tag:phone`, not ephemeral (a
    phone is often offline), made on euc-hel-0 straight into 1Password
    `Personal`, item `headscale-phone-authkey`, field `credential`:
    `headscale auth keys create tag:phone --reusable --expiry 2160h`.
    On the phone: Tailscale app → ⋮ → **Use custom coordination
    server** → `https://hs.<org>` → **Use an auth key**, paste it, then
    tap **Connect** (not Log in). A `tag:phone` node reaches no other
    node (`restrictedTags` in `inventory.nix`); the tailnet users reach
    it. A new key every 90 days; joined phones stay joined.

## Who pushes

| Cache | Who pushes | Who reads |
| --- | --- | --- |
| `dev` | the PCs and euc-hel-0 (`attic-cache-watch-store`: every new store path) | the PCs and euc-hel-0 |

- What euc-hel-0 builds for one PC lands in `dev`, so the next PC
  substitutes it, even after euc-hel-0 collects its store.
- Paths that came from cache.nixos.org are not pushed again
  (`upstreamKeyNames`).
- Only the dev machines read `dev`. euc-hel-0 is a trusted remote
  builder, so any PC (or an agent on one) can put any path into its
  store, and attic trusts what a push token sends (Nix cannot check an
  input-addressed path against its derivation). Never let anything that
  must not trust the dev machines read it.

## Headscale on the internet

Traefik (clanServices `ingress`, instance `front`) terminates TLS on 443
and proxies to Headscale on localhost; Headscale serves STUN on
3478/udp itself. The admin API and metrics listen on localhost only,
joining needs a pre-auth key, and the DERP relay serves only the
tailnet's nodes. The firewall (nftables) drops per-source floods: new
connections to 80 and 443 over 1/s (burst 60), and STUN over 20/s
(burst 100), per IPv4 address or IPv6 /64. Joined nodes hold one
connection and never hit it.

**CrowdSec** reads Traefik's access log and the journal of the machine's
sshd. An address that scans or attacks the site, or fails six SSH logins
in quick succession, is dropped for four hours: on 80, 443 and SSH alike.
SSH stays open to everybody who is not banned, also outside the tailnet.

- Never banned: the tailnet (`100.64.0.0/10`, `fd7a:115c:a1e0::/48`),
  private and link-local ranges, and the home: its public IPv4 address
  (`networks.home-wan.ipv4.cidr` in the values flake) and its IPv6
  prefix (`networks.home-lan.ipv6.cidr`).
- Open to a banned address: Tailscale's port (41641/udp), so the tailnet
  goes on, and the remote builder's sshd (22998; its log is not read).
- A login that succeeds never counts.
- It fails open: Traefik, Headscale and sshd do not depend on it. While
  it is down there are no new bans.
- **When the provider changes the home's addresses**, change them in
  external-systems/secrets, `nix flake update secrets` here, and deploy.
  Until then failed logins from the home can ban it.
- Locked out: go in over the tailnet or from another address, wait four
  hours, or use the KVM console of Hetzner Robot; then
  `ingress-cscli decisions delete --ip <address>`.
- Who is banned: `ingress-cscli decisions list`; why:
  `ingress-cscli alerts list`.
- Units: `ingress-front` (Traefik), `ingress-crowdsec` (the engine),
  `ingress-bans` (the firewall table), `ingress-bouncer` (fills it).

## Operating

- Deploy euc-hel-0 with `clan machines update euc-hel-0 --upload-inputs`
  (it builds on itself and cannot fetch the private `secrets` input).
- PCs with a graphical desktop show the Tailscale tray; whoever logs in
  becomes the Tailscale operator and can connect or switch from the
  tray. This comes from the clanServices `headscale` client (D125), not
  from modules.
- Push to `dev`: `systemctl status attic-cache-watch-store` (on a PC or
  euc-hel-0); it retries every 30 s while the tailnet is down.
- Nodes: `headscale nodes list`. infrastructure's test machines are
  ephemeral and leave by themselves.
- Cache: `systemctl status atticd attic-cache-caches`; data in
  `/var/lib/atticd` (the NVMe root). Objects unused for 30 days are
  collected every 12 hours.
- A PC's cache: `nix config show substituters` lists the attic
  `dev` cache; Nix falls back to cache.nixos.org after 5 s when the tailnet
  is down.
- The PCs' key expires after a year: make a new one and
  `clan vars set <pc> headscale-tailnet-authkey/authkey` on a branch
  (joined PCs stay joined).
- Tokens expire after a year: `clan vars generate euc-hel-0 --regenerate --generator attic-cache-tokens`
  on a branch, then set the PCs' `attic-cache-push/token` from
  `attic-cache-tokens/dev` again.
- atticd's database: `attic-cache-statistics` runs daily and keeps the
  statistics SQLite picks its indexes by. Without them each uploaded
  chunk makes it read every row of the table, and pushes crawl.

## Headscale's database

0.30 (a beta, the version the clanServices service runs) changes the
database at its first start, for good: 0.29 cannot be started on it
again. **Before the first deploy with 0.30**, make a copy. On euc-hel-0,
as root:

```sh
umask 077
mkdir -p /root/headscale-0.29
systemctl stop headscale      # joined machines keep their connections
nix run nixpkgs#sqlite -- /var/lib/headscale/db.sqlite ".backup '/root/headscale-0.29/db.sqlite'"
cp -a /var/lib/headscale/noise_private.key /var/lib/headscale/derp_server_private.key /root/headscale-0.29/
nix run nixpkgs#sqlite -- /root/headscale-0.29/db.sqlite 'PRAGMA integrity_check; SELECT count(*) FROM nodes;'
systemctl start headscale
```

`.backup` includes what is still in the write-ahead log; a `cp` of
`db.sqlite` alone does not. Expect `ok` and the number of nodes.

To go back to 0.29, over SSH at the public address (the tailnet may be
away), with the generation from before the deploy:

```sh
systemctl stop headscale
rm -f /var/lib/headscale/db.sqlite /var/lib/headscale/db.sqlite-wal /var/lib/headscale/db.sqlite-shm
install -m 0600 -o headscale -g headscale /root/headscale-0.29/db.sqlite /var/lib/headscale/db.sqlite
nixos-rebuild list-generations                                    # find the number N
nix-env -p /nix/var/nix/profiles/system --switch-generation N
/nix/var/nix/profiles/system/bin/switch-to-configuration switch   # starts Headscale 0.29
```

Machines that joined after the copy must join again.
