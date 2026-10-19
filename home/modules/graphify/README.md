# Graphify

`homeModules.graphify` installs Graphify in an isolated Python environment and exposes `graphify` and `graphify-mcp` without global Python, pip, or pydoc commands. The package is pinned in `overlays/pins.json` until nixpkgs ships a release with the Pi guard.

## Usage

```nix
{
    imports = [ nix-config.homeModules.graphify ];
    programs.graphify.enable = true;
}
```

`programs.graphify.package` selects the package and its optional dependencies:

```nix
programs.graphify.package = pkgs.graphify.overridePythonAttrs (old: {
    dependencies =
        old.dependencies
        ++ old.optional-dependencies.openai
        ++ old.optional-dependencies.watch;
});
```

The MCP entry point needs the package's `mcp` optional dependencies. The module does not enable Pi's Graphify integration or manage credentials.

Set `programs.graphify.piGuard.enable = true` to link the Pi guard extension at `~/.local/share/graphify/pi-guard`. Register it once with `pi install ~/.local/share/graphify/pi-guard`; the stable path follows package updates.

## Migrating from the overlay

Remove the standalone Graphify package from `home.packages`, enable the module, and preserve dependency overrides through `programs.graphify.package`. After applying the configuration, reinstall hooks in each repository:

```sh
graphify hook install
```

Hooks pin an absolute Nix store interpreter. Reinstall them after package updates and before garbage collection removes the old interpreter.

## Validation

```sh
nix build .#checks.x86_64-linux.graphify
```
