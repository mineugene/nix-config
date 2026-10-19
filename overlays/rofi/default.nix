# Neovim's GUI cursor uses blinkwait700-blinkon400-blinkoff250; upstream rofi
# toggles the text cursor at a fixed 1200ms interval.
final: prev: {
    rofi-unwrapped = prev.rofi-unwrapped.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./blink.patch ];
    });
    rofi = prev.rofi.override { rofi-unwrapped = final.rofi-unwrapped; };
}
