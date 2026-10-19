{ pkgs, ... }:
let
    withDebugpy = py: py.withPackages (ps: [ ps.debugpy ]);

    # Only pkgs.python3 keeps unversioned symlinks; expose the others by version.
    versioned =
        env: ver:
        pkgs.linkFarm "python-${ver}-versioned" [
            {
                name = "bin/python${ver}";
                path = "${env}/bin/python${ver}";
            }
        ];
in
{
    home.packages = [
        (withDebugpy pkgs.python3)
        (versioned (withDebugpy pkgs.python314) "3.14")
        (versioned pkgs.python311 "3.11")
        pkgs.uv
    ];

    home.sessionVariables = {
        UV_PYTHON_PREFERENCE = "only-system";
    };
}
