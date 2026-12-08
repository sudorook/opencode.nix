# A shell with OpenCode exactly as this service configures it (models, agents,
# permissions, tools), to try a change to ./default.nix or ./prompts without
# rebuilding the system:
#   nix-shell services/opencode
# It evaluates ./default.nix as it is, so it never needs editing. Like the
# installed one, it links ~/.config/opencode to its agents and commands.
{pkgs ? import <nixpkgs> {}}: let
  nixos = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    inherit (pkgs.stdenv.hostPlatform) system;
    modules = [./default.nix];
  };
in
  pkgs.mkShell {
    packages = [nixos.config.programs.opencode.finalPackage];
  }
