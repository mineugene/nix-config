{
    iosevka-ss04,
    nerd-font-patcher,
    python3,
    stdenvNoCC,
}:
let
    weights = [
        "Iosevka-Regular"
        "Iosevka-Bold"
    ];
    python = python3.withPackages (ps: [ ps.fonttools ]);
in
stdenvNoCC.mkDerivation {
    pname = "iosevka-ss04-nf";
    inherit (iosevka-ss04) version meta;

    nativeBuildInputs = [
        nerd-font-patcher
        python
    ];

    dontUnpack = true;

    renameFamilies = ./rename-iosevka-ss04-nf.py;
    filterLog = ./filter-patch-log.sh;
    weights = builtins.concatStringsSep " " weights;
    fontDir = "${iosevka-ss04}/share/fonts/truetype";

    # The patcher names output after the family, which repeats across weights.
    # Wide icon advances come from --variable-width-glyphs; the rename pass then
    # replaces the "Nerd Font Propo" name with the ss04 NF scheme.
    buildPhase = builtins.readFile ./build-nf.sh;
    installPhase = builtins.readFile ./install-nf.sh;
}
