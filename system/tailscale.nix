{ ... }:
{
  # AI Work uses a foreground Serve session in user/app-tray.nix.
  services.tailscale = {
    enable = true;
    # The local helper operates this daemon without interactive sudo prompts.
    extraSetFlags = [ "--operator=luke" ];
  };
}
