# AGENTS.md

The external-systems home fleet: clan machines on top of the org flakes.
This repo holds machines, the clan inventory, users and home's own clan
services only. Packages, overlays, nixpkgs and dev tooling come from
external-systems/pkgs (`org-pkgs`); NixOS/home-manager modules from
external-systems/modules; agent skills from external-systems/skills
(its own input here; modules follows it, so a skills change is `nix
flake update skills` and a deploy, with no modules bump); addresses and deploy targets from the values flake
(`secrets`: the private external-systems/secrets, pinned directly; nix
needs a GitHub token to fetch it). Public repo: no secrets and no IP
literals in git.

## Where things are
- Machines, tags and service instances: `inventory.nix`. One machine: `machines/<name>/` (`configuration.nix`; `disko.nix` is install-time truth, editing it means a wipe; `facter.json` is the hardware scan). `inventory.json` is clan-managed. What each machine is and runs: `documentation/docs/machines/<machine>.md`.
- Users: `users/<user>/default.nix` (the NixOS account and its home-manager profile), wired by the `users` instances in `inventory.nix`. `users/shared/`: modules two or more users share. User preferences go there; machine traits are tags.
- How a machine is reached: no machine sets `deploy.targetHost`. The clan CLI and `deploy` use a clan network (the tailnet, priority 2500; `internet` for euc-hel-0, 2000) and fall back to `clan.core.networking.targetHost`, which `flake-parts/nixosModules/deploy-address.nix` sets from the values flake (`hosts.<m>.addresses.lan-fixed`, else `hosts.<m>.targetHost`).
- Home's own clan services: `clanServices/` (`machine-type`, `tags`). `remote-builder` comes from external-systems/clanServices.
- Flake wiring: `flake-parts/` (import-tree, no import list); `clan.nix` passes the inventory and `specialArgs` (incl. `secrets`).
- Checks only this repo has: `checks.clan-vars-present` (every declared var is committed under `vars/`) and `checks.clan-exports-strict-eval` (every export the clan CLI reads evaluates); `check` also runs `clan vars check`.
- `sops/`, `vars/`: clan vars. Use the `clan` CLI; never hand-edit encrypted files. `clan` loads `SOPS_AGE_KEY` from 1Password through varlock (`.env.schema`) for that command only; there is no `.env`.
- The standard files (`flake.nix`, `devenv.*`, `documentation/`, `.github/`, `.vscode/`) are the same in every org repo: `references/flake-standard.md` in the external-systems skill. CI changes are pkgs PRs, never made here.

## Networking
- `hostSpec.networking.shim` (temporary, until netif in external-systems/clanServices): `wifi` mode (NetworkManager) is the default on machines whose `facter.json` has a WLAN controller; `static` mode is set per machine in `configuration.nix` from `secrets.hosts.<m>.links.<link>` and `secrets.networks.<network>`.
- Never write an address, interface or deploy target as a literal. A new machine's values go into not-secrets first (placeholders, which secrets' shape-parity check compares against), then secrets; then `nix flake update secrets` here.
- Is a machine online: `clan network ping <m>` (read its words, the exit code is 0 for "not reachable" too), then `tailscale status`, then `clan ssh <m>`.
- Deploy: `deploy switch <m>` (or `deploy boot <m>`, which reboots it) from the devenv shell (it provides the GitHub token nix needs for the private `secrets` input). It pings the machine first and builds here. Only when euc-hel-0 must build on itself, which has no token: `clan machines update euc-hel-0 --upload-inputs`.
- New or changed clan vars: `clan vars generate <m>` commits to the current branch, and `main` takes PRs only. Run it in a worktree: `worktree new vars-<m>-<topic>`, cd there, `clan vars generate <m>`, `git push -u origin HEAD`, open a PR; deploy from `main` after it merges. `clan machines update` generates missing vars too, so run it only once `clan vars check <m>` passes on `main`. `checks.clan-vars-present` fails CI on a branch with missing vars.

## Tool loop
- The shell is devenv. If `DEVENV_ROOT` is unset, run commands with `devenv shell -- <cmd>`.
- `git add` new files before any `nix` command.
- A new worktree needs one `devenv shell -- true` before its first commit (it installs the git hooks); never skip a hook.
- `fmt`, then `check` (`nix flake check` also evaluates every machine). Both must pass before a change is done.
- After `nix flake update org-pkgs` or `clanServices`, run `sync-locks` in the same commit.

## Tags
- A trait two or more machines share is a tag (`inventory.nix`); `configuration.nix` keeps only what that one machine has. Per-machine values for a tag are role settings (`roles.<tag>.machines.<m>.settings`).
- Hardware is not a tag: GPUs, Bluetooth and Wi-Fi set themselves up from `facter.json`. Override in `configuration.nix` only when detection is wrong.

## Rules
- Load the `nix-style` skill before editing any `.nix` file.
- One nixpkgs: never add a second nixpkgs input or `pkgs.unstable`.
- New packages go to external-systems/pkgs, new reusable modules to external-systems/modules; this repo only wires them.
- No dev-only inputs: formatting and docs come from org-pkgs (nix-style skill).
- kamrui-h1 and beelink are deployed: keep changes to their hardware, disks and users updatable in place (no wipe).
- A change to a machine's tags, users or `configuration.nix`, or a new machine, updates its page in `documentation/docs/machines/` (and the table in `index.md`) in the same PR.
- Work on a branch and open a PR. Never push to `main`. Push with `push`, never bare `git push`: the check is local (the `pre-push` hook runs `check`; GitHub Actions checks nothing) and `push` posts the status `local / flake-check` a merge needs.
- Never suggest running `clan vars generate` (or a `clan machines update` that would generate vars) on `main`: it commits there. Give the worktree steps above.
- Secrets: the org standard (external-systems skill, `references/secrets.md`). Tooling secrets come from 1Password through varlock (`.env.schema`); never create a `.env` or print a secret. Machine secrets are clan vars.
