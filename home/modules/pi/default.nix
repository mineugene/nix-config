{
    config,
    lib,
    piDevConfig,
    pkgs,
    ...
}:
let
    jsonFormat = pkgs.formats.json { };
    packageSource = "git:github.com/mineugene/pi-dev-config";
    pidevSettings = config.programs.pi-coding-agent.pidevSettings;
    settingsDefaults = {
        editorPaddingX = 1;
        enableInstallTelemetry = false;
        fullscreenScrollbar = "always";
        hideThinkingBlock = true;
        quietStartup = true;
        theme = "tokyo-night";
        tuiMode = "fullscreen";
        # pi's own trigger is the backstop for pi-dev-config's proactive one.
        compaction = {
            enabled = true;
            reserveTokens = 16384;
            keepRecentTokens = 24000;
        };
    };
    # The Copilot backend reserves output allowance from the advertised window,
    # so declare the usable window here. Claude models fit max_tokens per
    # request and need no override.
    copilotOverrides = builtins.mapAttrs (_: window: { contextWindow = window; }) {
        "gpt-5.6-terra" = 900000;
        "gpt-5.6-sol" = 900000;
        "gpt-5.6-luna" = 900000;
        "gpt-6-astra" = 850000;
        "gpt-6-sol" = 850000;
        "gpt-6-luna" = 850000;
        "mai-code-1.1-flash" = 120000;
    };
    settingsDir = "${config.home.homeDirectory}/.pi/agent";
    configureSettings = pkgs.writeShellApplication {
        name = "configure-pi-settings";
        runtimeInputs = [
            pkgs.coreutils
            pkgs.jq
        ];
        runtimeEnv = {
            PI_SETTINGS_DEFAULTS = builtins.toJSON settingsDefaults;
            PI_DECLARED_SETTINGS = builtins.toJSON pidevSettings;
            PI_SETTINGS_FILTER = ./jq/settings.jq;
            PI_DECLARED_FILTER = ./jq/declared-settings.jq;
        };
        text = builtins.readFile ./scripts/configure-settings.sh;
        # runtimeEnv quotes JSON values, which ShellCheck reads as split words.
        excludeShellChecks = [
            "SC2089"
            "SC2090"
        ];
    };
in
{
    options.programs.pi-coding-agent.pidevSettings = lib.mkOption {
        inherit (jsonFormat) type;
        default = { };
        description = ''
            pi-dev-config settings written into its writable pidev.json file.
            Each declared top-level key replaces the existing value outright,
            so removing a nested entry here also removes it on activation.
            Undeclared top-level keys are left untouched.
        '';
    };

    config = {
        programs.pi-coding-agent = {
            enable = true;
            extraPackages = [
                pkgs.git
                pkgs.nodejs
                pkgs.rtk
                piDevConfig.packages.${pkgs.stdenv.hostPlatform.system}.default
            ];
            keybindings = builtins.fromJSON (builtins.readFile (piDevConfig + "/keybindings.json"));
            models.providers.github-copilot.modelOverrides = copilotOverrides;
        };

        # Keep settings.json writable so pi can persist model and thinking changes.
        home.activation.configurePiDev = lib.hm.dag.entryAfter [ "linkGeneration" ] (
            "run ${lib.getExe configureSettings} ${
                lib.escapeShellArgs [
                    settingsDir
                    packageSource
                ]
            }"
        );
    };
}
