# Home Manager module: installs cornice, links its shell as the Quickshell
# config "cornice", runs it as a user service tied to the graphical session,
# and (optionally) adds the Hyprland Lua fragment that binds its surfaces.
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

    systemd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Run the bar as the user unit `cornice.service`, started with
          {option}`programs.cornice.systemd.target`. Home Manager restarts it
          when a switch changes the shell, so an update shows up without
          logging out. Turned off, the Hyprland fragment starts it instead.
        '';
      };

      target = lib.mkOption {
        type = lib.types.str;
        default = lib.attrByPath ["wayland" "systemd" "target"] "graphical-session.target" config;
        defaultText = lib.literalExpression "config.wayland.systemd.target";
        description = "The systemd user target that starts and stops the bar.";
      };
    };

    hyprland.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Append cornice's Hyprland fragment (overlay layer rule, Super+Alt
        surface binds, and the start hook when the user unit is off) to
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

    systemd.user.services.cornice = lib.mkIf cfg.systemd.enable {
      Unit = {
        Description = "cornice, a Quickshell bar for Hyprland";
        PartOf = [cfg.systemd.target];
        After = [cfg.systemd.target];
        ConditionEnvironment = "WAYLAND_DISPLAY";
        # Quickshell's live reload watches the old store paths, which never
        # change; a new shell restarts the unit instead.
        X-Restart-Triggers = ["${cfg.package.shell}"];
      };
      Service = {
        ExecStart = "${lib.getExe cfg.package} run";
        Restart = "on-failure";
        RestartSec = 1;
      };
      Install.WantedBy = [cfg.systemd.target];
    };

    wayland.windowManager.hyprland.extraConfig = lib.mkIf cfg.hyprland.enable (lib.mkAfter (
      builtins.readFile ./hyprland.lua
      + lib.optionalString (!cfg.systemd.enable) ''

        hl.on("hyprland.start", function()
        	hl.exec_cmd(cornice .. " start")
        end)
      ''
    ));
  };
}
