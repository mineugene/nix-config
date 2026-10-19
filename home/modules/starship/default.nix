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
    touchState = mkScript "starship-touch-state" ./touch-state.sh;
    resolveConfig = mkScript "starship-resolve-config" ./resolve-config.sh;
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
                style = "fg:text";
                format = "[$symbol$version]($style)   ";
            })
            {
                golang = "go";
                lua = "lua";
                nodejs = "js";
                rust = "rs";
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
            # Indent matching the interactive line: "╰" plus the character
            # format's own leading space and trailing space.
            continuation_prompt = "    ";

            format = lib.concatStrings [
                "[╭ ](fg:muted)"
                "$env_var"
                "$username"
                "$directory"
                "$git_branch"
                "$git_status"
                "$fill"
                "$custom"
                "$direnv"
                "$nix_shell"
                "$python"
                "$c"
                "$dotnet"
                "$golang"
                "$lua"
                "$nodejs"
                "$rust"
                "$cmd_duration"
                "$status"
                "$line_break"
                "[╰](fg:muted)"
                "$character"
            ];

            fill.symbol = " ";

            palette = "tokyo-night";

            palettes.tokyo-night = {
                base = "#1a1b26";
                muted = "#565f89";
                subtle = "#a9b1d6";
                text = "#c0caf5";
                sakura = "#f7768e";
                honey = "#e0af68";
                ember = "#ff9e64";
                jade = "#73daca";
                glacier = "#7dcfff";
                wisteria = "#bb9af7";
            };

            custom.yubikey_touch = {
                description = "Pending YubiKey touch";
                command = lib.getExe touchState;
                when = "${lib.getExe touchState} check";
                format = "[YK $output]($style)   ";
                style = "fg:sakura";
                shell = [
                    "sh"
                    "-c"
                ];
            };

            direnv = {
                disabled = false;
                format = "[$loaded]($style)[$allowed](fg:sakura)   ";
                allowed_msg = "";
                not_allowed_msg = " blocked";
                denied_msg = " denied";
                loaded_msg = "direnv";
                unloaded_msg = "";
                style = "fg:muted";
            };

            nix_shell = {
                style = "fg:muted";
                format = "[$state]($style)   ";
                heuristic = true;
                pure_msg = "nix";
                impure_msg = "nix impure";
                unknown_msg = "nix ?";
            };

            username = {
                style_user = "fg:honey";
                style_root = "fg:sakura";
                detect_env_vars = [
                    "!SSH_CONNECTION"
                    "!SSH_CLIENT"
                    "!SSH_TTY"
                ];
                format = "[$user]($style)   ";
                show_always = false;
            };

            env_var.ssh_identity = {
                variable = "STARSHIP_SSH_IDENTITY";
                format = "[$env_value]($style)   ";
                style = "fg:honey";
            };

            directory = {
                format = "[$path]($style)   ";
                home_symbol = "~";
                read_only = "  ";
                read_only_style = "fg:sakura";
                style = "fg:muted";
                truncate_to_repo = false;
                truncation_length = 2;
                truncation_symbol = "…/";
                use_os_path_sep = false;
            };

            git_branch = {
                symbol = "  ";
                style = "fg:glacier";
                format = "[$symbol$branch]($style)   ";
            };

            git_status = {
                style = "fg:glacier";
                format = lib.concatStrings [
                    "[$index_added](fg:wisteria)"
                    "[$index_modified](fg:wisteria)"
                    "[$index_deleted](fg:sakura)"
                    "[$worktree_added](fg:glacier)"
                    "[$worktree_modified](fg:glacier)"
                    "[$worktree_deleted](fg:sakura)"
                    "[$renamed](fg:subtle)"
                    "[$untracked](fg:glacier)"
                    "[$conflicted](bold fg:sakura)"
                    "[$stashed](fg:jade)"
                    "[$ahead_behind](fg:glacier)"
                    "   "
                ];
                index_added = "a";
                index_modified = "*";
                index_deleted = "d";
                worktree_added = "a";
                worktree_modified = "*";
                worktree_deleted = "d";
                renamed = "r";
                untracked = "?";
                conflicted = "!";
                stashed = "s";
                ahead = "A";
                behind = "B";
                diverged = "D";
            }
            // lib.optionalAttrs useWindowsStarship {
                windows_starship = windowsStarshipPath;
            };

            c = {
                symbol = "c";
                version_format = "\${raw}";
                style = "fg:text";
                format = "[$symbol$version]($style)   ";
            };

            dotnet = {
                symbol = ".net";
                version_format = "(\${raw})";
                style = "fg:text";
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
                style = "fg:text";
                format = "[$symbol$version($virtualenv)]($style)   ";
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
                format = " [$symbol]($style) ";
            };
        }
        // toolchainModules;
    };

    xdg.configFile."starship/root.toml".source = (pkgs.formats.toml { }).generate "starship-root.toml" (
        lib.recursiveUpdate config.programs.starship.settings {
            character = rootCharacter;
            env_var.ssh_identity.style = "fg:sakura";
        }
    );

    programs.zsh.initContent = lib.mkAfter (
        builtins.replaceStrings [ "@rootConfigPath@" ] [ rootConfigPath ] (
            builtins.readFile ./shell-env.zsh
        )
    );
}
