{
  description = "cornice: a Quickshell bar and desktop shell for Hyprland";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {
    self,
    nixpkgs,
  }: let
    systems = ["x86_64-linux" "aarch64-linux"];
    forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAll (pkgs: rec {
      cornice = pkgs.callPackage ./nix/package.nix {};
      default = cornice;
    });

    homeManagerModules = rec {
      cornice = import ./nix/module.nix self;
      default = cornice;
    };

    formatter = forAll (pkgs: pkgs.alejandra);
  };
}
