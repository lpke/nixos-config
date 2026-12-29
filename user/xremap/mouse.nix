let
  # factory function for creating maps that only apply to my mouse
  mouseOnly = map: map // {
    device = {
      only = [ "Logitech G903" ];
    } // (map.device or {});
  };
in
{
  # Logitech G903 buttons (piper setting / xremap value):
  #   left-front: Forward/BTN_EXTRA | left-back: Backward/BTN_SIDE
  #   right-front: Button 5/BTN_FORWARD, right-back: F20/KEY_F20
  #   wheel-left: Button 7/BTN_TASK, wheel-right: F23/KEY_F23

  # for key-to-key remaps (no combos/sequences)
  modmap = [
    (mouseOnly {
      name = "G903 Minecraft";
      mode = "local";
      application = {
        only = [ "/[Mm]inecraft/" ]; # 26.x calls itself com.mojang.minecraft
      };
      remap = {
        "BTN_EXTRA" = "i"; # left front - i
        "BTN_SIDE" = "s"; # left back - walk backward
        "BTN_FORWARD" = "KEY_F5"; # right front - third person
        "KEY_F20" = "KEY_F10"; # right back - F10
      };
    })

    (mouseOnly {
      name = "G903 Runelite";
      mode = "local";
      application = {
        only = [ "/runelite/" ];
      };
      remap = {
        "BTN_EXTRA" = { # left front - space (double fix)
          held = "SPACE";
          alone = [];
          alone_timeout_millis = 20;
          interruptable = true; # let mouse movement send the held key at once
        };
        "BTN_SIDE" = "ESC"; # left back - esc
        "BTN_FORWARD" = "BTN_MIDDLE"; # right front - middle mouse
        "KEY_F20" = [ "CTRL_L" "m" ]; # right back - retain RuneLite Ctrl+M
      };
    })

    (mouseOnly {
      name = "G903 WoW";
      mode = "local";
      window = {
        only = [ "/World of Warcraft/" ];
      };
      remap = {
        "BTN_EXTRA" = "n"; # left front - n
        "BTN_SIDE" = "TAB"; # left back - tab
        "BTN_FORWARD" = "i"; # right front - i
        "KEY_F20" = "ESC"; # right back - esc
      };
    })

    (mouseOnly {
      name = "G903 Default";
      remap = {
        "BTN_EXTRA" = { # left front - forward (double fix)
          held = "BTN_EXTRA";
          alone = [];
          alone_timeout_millis = 20;
          interruptable = true; # let mouse movement send the held key at once
        };
        "BTN_SIDE" = "BTN_SIDE"; # left back - backward
        "KEY_F20" = []; # right back - disabled
      };
    })
  ];

  # for shortcuts with modifiers
  keymap = [
    (mouseOnly {
      name = "G903 Default";
      remap = {
        "BTN_FORWARD" = "SUPER-w"; # right front - overview
        "BTN_TASK" = "C-SUPER-left"; # wheel-left - desktop left
        "KEY_F23" = "C-SUPER-right"; # wheel-right - desktop right
      };
    })
  ];
}
