{
    config,
    lib,
    pkgs,
    hostConfig ? {
        isWsl = false;
        users = { };
    },
    ...
}:
let
    userConfig = hostConfig.users.${config.home.username} or { };
    windowsUsername = userConfig.windowsUsername or null;
    useWindowsStarship = hostConfig.isWsl && windowsUsername != null;
    windowsStarshipPath = "/mnt/c/Users/${windowsUsername}/.cargo/bin/starship.exe";
    mkScript =
        name: src:
        pkgs.writeShellApplication {
            inherit name;
            runtimeInputs = [ pkgs.coreutils ];
            text = builtins.readFile src;
        };
    resolveConfig = mkScript "starship-resolve-config" ./scripts/resolve-config.sh;
    rootCharacter = {
        success_symbol = "[#](bold fg:sakura)";
        error_symbol = "[#](bold fg:sakura)";
        vimcmd_symbol = "[:](bold fg:sakura)";
    };
    rootConfigPath = "${config.xdg.configHome}/starship/root.toml";

    toolchainModules =
        builtins.mapAttrs
            (_: symbol: {
                inherit symbol;
                version_format = "\${raw}";
                style = "fg:muted";
                format = "[$symbol$version]($style)   ";
            })
            {
                bun = "bun";
                deno = "deno";
                golang = "go";
                lua = "lua";
                nodejs = "js";
                rust = "rs";
                zig = "zig";
            };
in
{
    # Windows must read a real file, not a Home Manager symlink, when
    # starship delegates git_status to the Windows binary.
    home.activation.resolveStarshipConfig = lib.mkIf useWindowsStarship (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
            "run ${lib.getExe resolveConfig} ${lib.escapeShellArg config.programs.starship.configPath}"
        )
    );

    programs.starship = {
        enable = true;
        enableZshIntegration = true;
        configPath = "${config.xdg.configHome}/starship/config.toml";

        settings = {
            add_newline = false;
            command_timeout = 300;
            scan_timeout = 10;
            continuation_prompt = "│ ";

            format = lib.concatStrings [
                "$env_var"
                "$username"
                "$directory"
                "$git_branch"
                "$git_status"
                "[ ](bg:surface)"
                "[](fg:surface)"
                "  "
                "$direnv"
                "$azure"
                "$jobs"
                "$line_break"
                "$character"
            ];

            right_format = lib.concatStrings [
                "$zig"
                "$rust"
                "$deno"
                "$bun"
                "$nodejs"
                "$lua"
                "$golang"
                "$dotnet"
                "$cpp"
                "$c"
                "$python"
                "$nix_shell"
                "$cmd_duration"
                "$status"
            ];

            palette = "tokyo-night";

            palettes.tokyo-night = {
                base = "#1a1b26";
                surface = "#16161e";
                overlay = "#0c0e14";
                muted = "#565f89";
                subtle = "#a9b1d6";
                text = "#c0caf5";
                sakura = "#f7768e";
                honey = "#e0af68";
                ember = "#ff9e64";
                bamboo = "#9ece6a";
                jade = "#73daca";
                glacier = "#7dcfff";
                cobalt = "#7aa2f7";
                wisteria = "#bb9af7";
                orchid = "#9d7cd8";
                hl_lo = "#292e42";
                hl_mid = "#283457";
                hl_hi = "#3b4261";
            };

            direnv = {
                disabled = false;
                # loaded vs not loaded is the only distinction worth the width;
                # `direnv status` carries the allow/deny detail.
                format = "[$loaded rc]($style)   ";
                allowed_msg = "";
                not_allowed_msg = "";
                denied_msg = "";
                loaded_msg = "";
                unloaded_msg = "";
                style = "fg:muted";
            };

            nix_shell = {
                style = "fg:muted";
                format = "[$state]($style)([ \\($name\\)](fg:text))   ";
                heuristic = false;
                pure_msg = "󰜗";
                impure_msg = "󰼩";
                unknown_msg = "󰼩";
            };

            username = {
                style_user = "fg:wisteria";
                style_root = "fg:sakura";
                detect_env_vars = [
                    "!SSH_CONNECTION"
                    "!SSH_CLIENT"
                    "!SSH_TTY"
                ];
                format = "[](fg:overlay)[ $user ](bg:overlay $style)[](fg:overlay bg:surface)[ ](bg:surface)";
                show_always = true;
            };

            env_var.ssh_identity = {
                variable = "STARSHIP_SSH_IDENTITY";
                style = "fg:wisteria";
                format = "[](fg:overlay)[ $env_value ](bg:overlay $style)[](fg:overlay bg:surface)[ ](bg:surface)";
            };

            directory = {
                format = "[ $path ](bg:surface $style)";
                home_symbol = " ";
                read_only = "  ";
                read_only_style = "fg:sakura";
                style = "fg:text";
                repo_root_format = "[ $before_root_path]($before_repo_root_style bg:surface)[$repo_root]($repo_root_style bg:surface)[$path]($style bg:surface)";
                before_repo_root_style = "fg:muted";
                repo_root_style = "fg:text";
                truncate_to_repo = false;
                truncation_length = 4;
                truncation_symbol = "…/";
                use_os_path_sep = false;
            };

            git_branch = {
                symbol = " ";
                style = "fg:glacier";
                format = "[   $symbol$branch](bg:surface $style)";
            };

            git_status = {
                style = "fg:glacier";
                format = lib.concatStrings [
                    "("
                    "[ ](bg:surface)"
                    "[$index_added](bg:surface fg:wisteria)"
                    "[$index_modified](bg:surface fg:wisteria)"
                    "[$index_deleted](bg:surface fg:sakura)"
                    "[$worktree_added](bg:surface fg:glacier)"
                    "[$worktree_modified](bg:surface fg:glacier)"
                    "[$worktree_deleted](bg:surface fg:sakura)"
                    "[$renamed](bg:surface fg:subtle)"
                    "[$untracked](bg:surface fg:glacier)"
                    "[$conflicted](bg:surface bold fg:sakura)"
                    "[$stashed](bg:surface fg:jade)"
                    "[$ahead_behind](bg:surface fg:glacier)"
                    ")"
                ];
                index_added = "+";
                index_modified = "±";
                index_deleted = "-";
                worktree_added = "A";
                worktree_modified = "U";
                worktree_deleted = "R";
                renamed = "r";
                untracked = "?";
                conflicted = "!";
                stashed = "s";
                ahead = "⇡";
                behind = "⇣";
                diverged = "Y";
            }
            // lib.optionalAttrs useWindowsStarship {
                windows_starship = windowsStarshipPath;
            };

            c = {
                symbol = "c";
                version_format = "\${raw}";
                style = "fg:muted";
                format = "[$symbol$version]($style)   ";
            };

            cpp = {
                symbol = "c++";
                version_format = "\${raw}";
                style = "fg:muted";
                format = "[$symbol$version]($style)   ";
                disabled = false;
            };

            azure = {
                symbol = "az";
                style = "fg:muted";
                format = "[$symbol $subscription]($style)   ";
                disabled = false;
                subscription_aliases = {
                    "SUB-IT-DEVTEST-ESO-GeneralWorkloads" = "test";
                    "SUB-IT-PROD-ESO-GeneralWorkloads" = "prod";
                    "N/A(tenant level account)" = "tenant-only";
                };
            };

            jobs = {
                symbol = "jobs ";
                style = "fg:honey";
                format = "[$symbol$number]($style)   ";
            };

            dotnet = {
                symbol = ".net";
                version_format = "(\${raw})";
                style = "fg:muted";
                detect_extensions = [
                    "sln"
                    "csproj"
                    "fsproj"
                    "xproj"
                ];
                detect_files = [
                    "global.json"
                    "project.json"
                    "Directory.Build.props"
                    "Directory.Build.targets"
                    "Packages.props"
                ];
                format = "[$symbol$version]($style)   ";
                heuristic = true;
            };

            python = {
                symbol = "py";
                version_format = "\${raw}";
                style = "fg:muted";
                format = "[$symbol$version]($style)([ \\($virtualenv\\)](fg:text))   ";
            };

            cmd_duration = {
                min_time = 2000;
                show_milliseconds = false;
                style = "fg:muted";
                format = "[$duration]($style)   ";
            };

            status = {
                style = "fg:honey";
                format = "[$symbol$common_meaning$signal_name$maybe_int]($style)";
                symbol = "󰣑  ";
                disabled = false;
            };

            character = {
                success_symbol = "[%](bold fg:glacier)";
                error_symbol = "[%](bold fg:sakura)";
                vimcmd_symbol = "[:](bold fg:glacier)";
                format = "[$symbol]($style) ";
            };
        }
        // toolchainModules;
    };

    xdg.configFile."starship/root.toml".source = (pkgs.formats.toml { }).generate "starship-root.toml" (
        lib.recursiveUpdate config.programs.starship.settings {
            character = rootCharacter;
            directory.home_symbol = "/root";
        }
    );

    programs.zsh.initContent = lib.mkAfter (
        builtins.replaceStrings [ "@rootConfigPath@" ] [ rootConfigPath ] (
            builtins.readFile ./zsh/shell-env.zsh
        )
    );
}
