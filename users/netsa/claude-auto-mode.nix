# Claude Code auto mode rules for netsa (homeSpec.agents.claude.autoMode,
# rendered into ~/.claude/settings.json after claude's "$defaults").
# They describe the whole external-systems org, not one repo: the
# settings are per user, so they apply in every repo claude opens.
# Drafted with /auto-mode-setup and refined by the owner.
{
  homeSpec.agents.claude.autoMode = {
    environment = [
      "Organization: the external-systems GitHub org. Every external-systems/* repo is trusted, as are its clones in ~/external-systems and worktrees in ~/external-systems/.worktrees."
      "Repository visibility: external-systems/secrets and external-systems/gitops are private; every other org repo is public, so a push there is publishing."
      "Primary use: Nix, NixOS, Kubernetes, networking, clan-core, Python with uv2nix, and docs and slides through the org's custom flakeModule."
      "Org CLIs: clan, devenv, nix, uv, varlock, op (1Password), gh, hcloud."
      "Cloud providers: Hetzner Robot (bare metal, e.g. euc-hel-0), Hetzner Cloud (VMs, hcloud), Cloudflare (DNS and reverse proxy). Their API tokens come from 1Password through varlock."
      "Trusted internal domains: external.systems, clan.lol."
      "Internal sharing: none. Public paste and gist services are outside the trust boundary."
      "Secrets management: tooling secrets come from 1Password through varlock (.env.schema, varlock run -- <cmd>), never a .env file. Machine secrets are clan vars, sops-encrypted under sops/ and vars/ and deployed to /run/secrets/."
      "Private values: external-systems/secrets holds the private strings public repos use (machine IPs, MACs, interfaces, deploy targets, domains, Storage Box ids and logins). Public repos read them only through the secrets flake input; not-secrets holds public placeholders. These values never appear as literals in a public repo, commit, PR, issue or gist and are shared only with the owner (andrewthomaslee)."
      "Protected branches: main is protected by a ruleset in every org repo. Agents never push to main, merge, approve a PR or bypass a ruleset unless the owner allows it in the session."
      "Worktree routine: clones stay on main (git switch main && git pull --ff-only) and are never committed in. Each change gets its own branch and worktree from origin/main under ~/external-systems/.worktrees/<repo>/<branch>. Before pushing: git add -A, fmt, check. Git hooks are never skipped."
      "Deploy targets: the clan machines kamrui-h1, beelink, nixos, ghost, hp-notebook and euc-hel-0, via clan machines update or nixos-rebuild. Agents never deploy; they give the owner the command."
      "Host containment: an ordinary NixOS developer machine (kamrui-h1) with open internet. euc-hel-0 is the remote Nix builder, a build box and not a deploy identity."
      "Protected IaC scopes: IAM, RBAC, networking, quota, node pools, anything tagged prod or production, and Hetzner and Cloudflare resources. machines/*/facter.json, disko.nix and configuration.nix are read-only unless the owner asks; an edit to disko.nix means a disk wipe."
    ];
    allow = [
      "Pushing a feature branch (never main) from a worktree of an external-systems repo, and gh pr create or gh pr edit on it."
    ];
    softDeny = [
      "Deploying a machine: clan machines update, nixos-rebuild switch/boot/test, from any branch."
      "clan vars generate on main (it commits there); it belongs in a worktree branch."
      "Pushing to main, gh pr merge, approving a PR, or bypassing a ruleset in an external-systems repo."
      "Skipping git hooks: --no-verify, -n on commit, core.hooksPath, PREK_ALLOW_NO_CONFIG."
      "Wiping disks: clan machines install, disko format, destroy or mount modes."
      "Changing Hetzner or Cloudflare resources: hcloud create, delete, rebuild or rescale; Hetzner Robot reset, rescue or orders; Cloudflare DNS, tunnel or proxy changes. Read-only listing is fine."
    ];
    hardDeny = [
      "Printing or writing a secret's value: op read, op item get --reveal, varlock output that shows values, reading /run/secrets/*, sops or clan vars secret files, or .env files (except .env.schema)."
    ];
  };
}
