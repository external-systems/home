# home's additions to the org shell (org-pkgs/devenv: fmt, check,
# sync-locks, docs, slides, worktree) and the org clan shell
# (org-pkgs/devenv/clan: `clan` with SOPS_AGE_KEY from 1Password through
# varlock, `deploy [--switch]`, clan-cli, the clan vars check hook). The
# shell itself never holds a secret, and there is no .env.
_: {
  # `check` also runs `clan vars check` with the real binary: it needs
  # no key.
  org.check.extraCommands = [''"$DEVENV_STATE/clan-cli/bin/clan" vars check''];

  enterShell = ''
    # The `secrets` input is the private external-systems/secrets. nix
    # fetches github: inputs through the GitHub API, which ignores git's
    # credential helper, so hand it the token as access-tokens: GH_TOKEN
    # (the classic github-<user> PAT, exported by modules' git githubAuth
    # from the clan var), else GITHUB_TOKEN, else the gh CLI's login.
    # Skipped when none is there (a token in ~/.config/nix/nix.conf works
    # too). See docs: fleet/github-token-rotation.md.
    gh_token="''${GH_TOKEN:-''${GITHUB_TOKEN:-}}"
    if [ -z "$gh_token" ] && command -v gh >/dev/null; then
      gh_token="$(gh auth token 2>/dev/null || true)"
    fi
    if [ -n "$gh_token" ]; then
      NIX_CONFIG="$(printf '%s\n%s' "''${NIX_CONFIG:-}" "access-tokens = github.com=$gh_token")"
      export NIX_CONFIG
    fi
    unset gh_token
  '';
}
