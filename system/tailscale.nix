{ ... }:
{
  # NixOS owns the boot-starting daemon; personal serve profiles and policy
  # live in the private tailscale-config checkout.
  services.tailscale = {
    enable = true;
    # The local helper operates this daemon without interactive sudo prompts.
    extraSetFlags = [ "--operator=luke" ];
  };
}
