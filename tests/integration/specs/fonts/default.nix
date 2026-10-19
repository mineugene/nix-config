{
    pkgs,
    iosevka-ss04,
    iosevka-ss04-nf,
}:
let
    manifest = pkgs.writeText "fonts-manifest.json" (
        builtins.toJSON {
            variants = [
                {
                    package = "iosevka-ss04";
                    path = "${iosevka-ss04}/share/fonts/truetype";
                    families = [
                        "Iosevka"
                        "Iosevka Term"
                        "Iosevka Fixed"
                    ];
                }
                {
                    package = "iosevka-ss04-nf";
                    path = "${iosevka-ss04-nf}/share/fonts/truetype";
                    families = [
                        "Iosevka NF"
                        "IosevkaTerm NF"
                        "IosevkaFixed NF"
                    ];
                }
                {
                    package = "ibm-plex.sans-condensed";
                    path = "${pkgs.ibm-plex."sans-condensed"}/share/fonts";
                    families = [ "IBM Plex Sans Condensed" ];
                }
                {
                    package = "ibm-plex.serif";
                    path = "${pkgs.ibm-plex.serif}/share/fonts";
                    families = [ "IBM Plex Serif" ];
                }
            ];
            fallback = {
                package = "nerd-fonts.symbols-only";
                path = "${pkgs.nerd-fonts.symbols-only}/share/fonts/truetype/NerdFonts/Symbols/SymbolsNerdFont-Regular.ttf";
                codepoints = [
                    57520 # U+E0B0
                    58874 # U+E5FA
                    58901 # U+E615
                    59136 # U+E700
                    60000 # U+EA60
                    61527 # U+F057
                    61528 # U+F058
                    61563 # U+F07B
                    61728 # U+F120
                    61820 # U+F17C
                    62514 # U+F432
                    983041 # U+F0001
                ];
            };
        }
    );
in
pkgs.runCommandLocal "fonts-check" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (ps: [ ps.fonttools ])) ];
    fontManifest = manifest;
    fontTest = ./fonts.py;
    # A profile merges every font package into one env, so the variants must
    # not share output paths.
    fontEnv = pkgs.buildEnv {
        name = "fonts-check-env";
        paths = [
            iosevka-ss04
            iosevka-ss04-nf
        ];
    };
} (builtins.readFile ./fonts-check.sh)
