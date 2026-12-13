# Home Manager module: installs cornice, links its shell as the Quickshell
# config "cornice", and (optionally) adds the Hyprland Lua fragment that
# starts it with the session and binds its surfaces.
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.cornice;
in {
  options.programs.cornice = {
    enable = lib.mkEnableOption "cornice, a Quickshell bar and desktop shell for Hyprland";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "cornice.packages.\${system}.default";
      description = "The cornice package to use.";
    };

    hyprland.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Append cornice's Hyprland fragment (start with the session, overlay
        layer rule, Super+Alt surface binds) to
        `wayland.windowManager.hyprland.extraConfig`. The fragment is written
        for Hyprland's Lua config; turn this off with a hyprlang config and
        bind `cornice <surface>` yourself.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      cfg.package
      pkgs.quickshell
    ];

    xdg.configFile."quickshell/cornice".source = cfg.package.shell;

    wayland.windowManager.hyprland.extraConfig = lib.mkIf cfg.hyprland.enable (lib.mkAfter (builtins.readFile ./hyprland.lua));
  };
}
