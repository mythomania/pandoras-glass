# Extensions of other programs

The user: "vsix viewer + install into vscode/codium/openvscode-server/code-server, whatever's detected", and "extension managers for various apps", "updating etc etc".

Built for VS Code, VSCodium, OpenVSCode Server and code-server: a `.vsix` file opens as a page with "Install…" and "Uninstall…", and "Extensions" (`pdog do app_extensions`) lists installed extensions with "Update…" and "Uninstall…". Changes can be undone while the packages that undo needs are still kept.

Code: `lua/extensions/` (`extensible.lua` is the interface), `lua/pdog/changing_extensions.lua` (confirmation and undo), `lua/pdog/viewers/extension.lua`, `lua/pdog/startup/extensions.lua`.

## Reasons and limits

- "Install…" is only offered on the extension's page, so nobody installs what they haven't been shown.
- The page doesn't play down what an extension can do: VS Code's documentation says extensions have "the same permissions as VS Code itself". The publisher is only what the file claims.
- The list is labeled "Extensions", not "App extensions", because "app" in the search means applications.
- Not found: `code-insiders`, Flatpak installations, portable ones not in `PATH`.
- Only the default profile is shown.
- Whether an extension is enabled isn't shown: no VS Code command tells it.
- An extension installed from a file is left out of automatic updates, also when undo installed it.
- `code` reports success when uninstalling an extension that is a link to another folder (as home-manager and developers make them) but leaves the link, so linked extensions are treated as unchangeable.

## Updates

"Update…" has the program fetch the newest version from its own marketplace. Available updates aren't listed: no command tells them, so the app would have to ask marketplaces itself. That takes a client for the gallery API, knowing which marketplace each program is configured to use, network access only on request, and checking which versions each program can run.

- Open VSX has a [VS Code-compatible API](https://open-vsx.org/vscode/gallery). Its [terms](https://open-vsx.org/documents/terms-of-use.md) (February 11, 2021) don't forbid other programs; each extension has its publisher's license, and addresses can be blocked.
- Microsoft's marketplace terms, as quoted by the VSCodium and code-server documentation (the original wasn't read): "you may only install and use Marketplace Offerings with Visual Studio Products and Services".

## Other programs

Checked against the interface on paper only:

- GNOME Shell fits: `gnome-extensions list`, `info`, `install FILE --force`, `uninstall`. Extensions under `/usr/share` can't be changed, an installed one loads at the next login, and there is no update command.
- Firefox and Chromium can only be listed (one program per profile): no command installs or removes extensions.

## Testing

- `bin/luajit lua/pdog_tests/run.lua extensions` covers manifest parsing, and undo against a made-up program.
- Tried with VS Code 1.147, sandboxed without network, with separate extension and data folders. The other three programs were only tried as stand-ins that accept the same arguments.
- Not tried: an update that finds a newer version.
