# Remote builder (euc-hel-0)

The service lives in
[external-systems/clanServices](https://github.com/external-systems/clanServices/tree/main/services/remote-builder)
(`remote-builder`); its README is the full reference. home's inventory
instance is also named `remote-builder`, so its vars keep the names below.

Remote nix builds in the style of [nixbuild.net](https://docs.nixbuild.net/getting-started/),
on machines of this clan.

- **server** runs the instance's own sshd
  (`remote-builder-remote-builder-sshd`) on its own port with its own host
  key (`remote-builder-host-key`) and user `rb-remote-builder`. It runs
  `nix-daemon --stdio` and nothing else: public keys only, every key line
  `restrict` with the forced command, modern algorithms only, a sandboxed
  unit. The machine's own sshd is not touched. The instance is
  **untrusted**: a client cannot put a path of its choice into the store.
  The server signs what it builds (`remote-builder-signing-key`). Builds run
  in `remote-builder.slice` (CPU weight 20, memory limit 80%). It advertises
  `benchmark`, `big-parallel`, `kvm` and `nixos-test`, and builds
  `aarch64-linux` through binfmt emulation.
- **client** gets its own key pair (`remote-builder-client`), a
  `nix.buildMachines` entry per system class, `builders-use-substitutes`,
  and the ssh alias `remote-builder-euc-hel-0` (address, port, user, pinned
  host key, `StrictHostKeyChecking yes`). Plain `ssh euc-hel-0` stays the
  machine's own.
- **CI** has the shared key `remote-builder-ci` (`ciKey.enabled`). It is
  authorized like a client key and is untrusted too. Its private half is
  never deployed.

## Order of operations

```sh
clan vars generate <server> <client>...   # keys, host key, signing key
clan machines update <server>             # authorizes the client keys
clan machines update <client>...          # buildMachines + known_hosts
```

Run `clan vars generate` in a worktree, never on `main` (`AGENTS.md`).

## Try it

On a client:

```sh
sudo nix store info --store ssh-ng://remote-builder-euc-hel-0   # as root, like nix-daemon
nix build --max-jobs 0 --option substituters '' --impure --expr \
  'with import <nixpkgs> {}; runCommand "proof-${toString builtins.currentTime}" {} "echo ok > $out"'
  # local jobs off and a fresh derivation: must build remotely
  # (never --rebuild with --max-jobs 0: Nix runs check builds locally)
```

An untrusted builder refuses an input the client built itself. Build with
`--max-jobs 0` when that happens.

## In this fleet

`inventory.nix` makes `euc-hel-0` the server (address from the values flake)
and every `pc`-tagged machine a client. It is a Hetzner Robot Xeon W-2295
(18 cores), so VM tests (`kvm`, `nixos-test`) and big builds go there.

## CI

The owner copies the key and the connection into a repo's CI secrets. The
private key goes from `clan` into `gh` and is never printed:

```sh
clan vars get euc-hel-0 remote-builder-ci/id_ed25519 \
  | gh secret set REMOTE_BUILDER_KEY -R external-systems/<repo>
clan vars get euc-hel-0 remote-builder-host-key/ssh_host_ed25519_key.pub \
  | gh secret set REMOTE_BUILDER_HOST_KEY -R external-systems/<repo>
ssh -G remote-builder-euc-hel-0 | awk '$1 == "hostname" {print $2}' \
  | gh secret set REMOTE_BUILDER_HOST -R external-systems/<repo>
ssh -G remote-builder-euc-hel-0 | awk '$1 == "port" {print $2}' \
  | gh secret set REMOTE_BUILDER_PORT -R external-systems/<repo>
```

The runner writes root's ssh config from those secrets (user
`rb-remote-builder`, `HostKeyAlias remote-builder`) and builds with
`--max-jobs 0 --builders 'ssh-ng://remote-builder ...'`. The workflow step is
in the service README, section "CI".
