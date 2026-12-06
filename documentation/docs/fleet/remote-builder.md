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
  **trusted**: the PCs are one trust domain (root on each is the owner's),
  and an untrusted builder refuses every input a client built itself
  (clanServices limit L5), which broke ordinary builds. Every client key
  can therefore put any path into the store. The server signs what it builds (`remote-builder-signing-key`). Builds run
  in `remote-builder.slice` (CPU weight 20, memory limit 80%). It advertises
  `benchmark`, `big-parallel`, `kvm` and `nixos-test`, and builds
  `aarch64-linux` through binfmt emulation.
- **client** gets its own key pair (`remote-builder-client`), a
  `nix.buildMachines` entry per system class, `builders-use-substitutes`,
  and the ssh alias `remote-builder-euc-hel-0` (address, port, user, pinned
  host key, `StrictHostKeyChecking yes`). Plain `ssh euc-hel-0` stays the
  machine's own.
- **CI** has no key: a trusted server serves no other instance (DP-B1),
  and a CI key would be trusted too. CI that needs a builder gets its own
  untrusted instance on another machine.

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
sudo nix store info --store ssh-ng://remote-builder-euc-hel-0   # as root, like nix-daemon: Trusted: 1
nix build --max-jobs 0 --option substituters '' --impure --expr \
  'with import <nixpkgs> {}; runCommand "proof-${toString builtins.currentTime}" {} "echo ok > $out"'
  # local jobs off and a fresh derivation: must build remotely
  # (never --rebuild with --max-jobs 0: Nix runs check builds locally)
```


## In this fleet

`inventory.nix` makes `euc-hel-0` the server (address from the values flake)
and every `pc`-tagged machine a client. It is a Hetzner Robot Xeon W-2295
(18 cores), so VM tests (`kvm`, `nixos-test`) and big builds go there.

## CI

No CI key today (see above). The old shared var `remote-builder-ci` is
left in `vars/` unused; the clanServices README, section "CI", says how a
CI instance is wired when one is added.
