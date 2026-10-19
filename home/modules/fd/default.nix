{ ... }:
{
    programs.fd = {
        enable = true;
        ignores = [
            ".git/"
            ".npm/"
            "node_modules/"
            "package-lock.json"
            ".vscode/"
            ".cache/"
        ];
    };

    programs.zsh.shellAliases = {
        fd = "fd --hidden --strip-cwd-prefix --color=auto";
    };
}
