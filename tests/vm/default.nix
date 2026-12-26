{ nixpkgs ? <nixpkgs> }:
let
  vm = import "${nixpkgs}/nixos/lib/eval-config.nix" { system = builtins.currentSystem; modules = [ ./computer.nix ]; };
in vm.config.system.build.vm
