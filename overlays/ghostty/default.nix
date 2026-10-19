# Neovim's GUI cursor uses blinkwait700-blinkon400-blinkoff250; upstream ghostty
# toggles the cursor at a fixed 600ms interval.
final: prev: {
    ghostty = prev.ghostty.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
            ./blink.patch
            ./glslang-memory.patch
        ];
    });
}
