{ pkgs, lib, ... }:
let
  tray = pkgs.callPackage ../pkgs/app-tray {};
  command = pkgs.writeShellApplication {
    name = "ai-work";
    runtimeInputs = with pkgs; [ nodejs_24 coreutils systemd jq tailscale xdg-utils ];
    text = builtins.readFile ../pkgs/ai-work/control.sh;
  };
  sharing = mode: {
    Unit = {
      Description = "AI Work ${mode} access";
      BindsTo = [ "ai-work.service" ];
      After = [ "ai-work.service" ];
    };
    Service = {
      Environment = "PATH=${lib.makeBinPath [ pkgs.tailscale ]}";
      ExecStart = "${pkgs.nodejs_24}/bin/node ${../pkgs/ai-work/share.mjs} ${mode}";
      RuntimeDirectory = "ai-work-${mode}";
      RuntimeDirectoryMode = "0700";
      # The user manager can start before tailscaled is ready.
      Restart = "on-failure";
      RestartSec = "10s";
      RestartSteps = 4;
      RestartMaxDelaySec = "2min";
    };
    # Enable once per boot. A tray switch can still stop either bridge independently.
    Install.WantedBy = [ "default.target" ];
  };
in {
  home.file.".local/bin/app-tray-daemon".source = "${tray}/bin/app-tray-daemon";
  home.file.".local/bin/ai-work".source = "${command}/bin/ai-work";
  systemd.user.services = {
    ai-work = {
      Unit = {
        Description = "AI Work";
        ConditionPathExists = "%h/.local/src/ai-work/bin/ai-work";
      };
      Service = {
        ExecStart = "%h/.local/src/ai-work/bin/ai-work serve";
        Environment = [
          "PATH=${lib.makeBinPath [ pkgs.nodejs_24 pkgs.coreutils ]}:/run/current-system/sw/bin"
          "AI_WORK_SHARED_SKILLS=1"
        ];
        Restart = "on-failure";
        RestartSec = "5s";
        UMask = "0077";
      };
      Install.WantedBy = [ "default.target" ];
    };
    ai-work-tray = {
      Unit = {
        Description = "AI Work tray";
        After = [ "graphical-session.target" "ai-work.service" ];
        PartOf = [ "graphical-session.target" ];
        ConditionPathExists = "%h/.local/share/app-tray/tray_linux.py";
      };
      Service = {
        ExecStart = "${tray}/bin/app-tray-daemon --command %h/.local/bin/ai-work";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
    ai-work-lan = sharing "lan";
    ai-work-remote = sharing "remote";
  };
}
