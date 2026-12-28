{ config, lib, pkgs, ... }:

# NVIDIA driver and the kernel it needs.
#
# The 26.11 default (620) has open reports of multi-monitor freezes under KWin
# Wayland: https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1553
# 595 and 615 do not build on kernel 7.4, so the kernel stays on the 6.18 LTS.
# Kernel 7.4 also hides the RAM temperatures while the BIOS sets SPD Write Disable.
# Remove the pins together once a newer driver is confirmed good.
let
  driver = kernelPackages: kernelPackages.nvidiaPackages.mkDriver;
in
{
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    nvidiaSettings = true;
    open = false;
    # openSha256 also supplies the GSP firmware used by the proprietary module.
    package = driver config.boot.kernelPackages {
      version = "595.112.13";
      sha256_64bit = "sha256-eGve3LL+5T3KxifNve6aJfysUMesfGYLI5gzTCXMgz8=";
      openSha256 = "sha256-9n9MVztvpVGfCaJ5trPabAHq0ytU/lWpvaXULnauuW8=";
      settingsSha256 = "sha256-+z13OsbYs54GF9jkNizfwGoFmiymwlqRbv9mEKfXfcQ=";
      persistencedSha256 = "sha256-wTd0ScXLkbAX9AkL32+xJX2JHysDCJvL1WcyFJThVpo=";
    };
  };

  # Fallback driver as its own boot menu entry.
  specialisation.nvidia-615.configuration = { config, ... }: {
    hardware.nvidia.package = lib.mkForce (driver config.boot.kernelPackages {
      version = "615.78.08";
      sha256_64bit = "sha256-Pj9t3cLudnoIGFMAr3vjyyhuznZpjS3eNSRZl4LQf/4=";
      openSha256 = "sha256-HBINiOjL0ZJLIAJeNIBYHBnwgUXtNwPPtnFpAI1YwF4=";
      settingsSha256 = "sha256-inDRpG02sdDgHmlqgu/DsgK8OFdOt1fZIYyXdhlGC/c=";
      persistencedSha256 = "sha256-RzeR6Ldct6MUxjnXRyThdh5Y3jjMehTVg85MtwuWNX4=";
    });
  };
}
