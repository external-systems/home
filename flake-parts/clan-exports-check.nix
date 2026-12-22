# checks.clan-exports-strict-eval: every export leaf evaluates. The clan
# CLI reads the whole export tree (`clan.?exports`) to find the networks
# a machine is reached over; an export option without a value passes
# every other check and fails only then, in the middle of a deploy.
# `nix flake check` evaluates checks, so a throw here fails `check`.
{self, ...}: {
  perSystem = {pkgs, ...}: {
    checks.clan-exports-strict-eval = pkgs.runCommand "clan-exports-strict-eval" {
      exportsJson = builtins.toJSON self.clan.exports;
    } "touch $out";
  };
}
