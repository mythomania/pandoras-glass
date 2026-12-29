# Extensions of other programs

The user: "vsix viewer + install into vscode/codium/openvscode-server/code-server, whatever's detected", and "extension managers for various apps", "updating etc etc". The rest here was concluded by an LLM.

## What is built

- **A `.vsix` file opens as a page** (`ways/extension.lua`, through the Way for documents): name, version, publisher, what it can do, when its code starts, what it adds, its files with compiled programs named, and its readme last, below a heading that says whose it is. It's also an archive ("Show as archive"). A manifest that can't be read opens as the archive, with the reason.
- **What it can do** isn't played down: VS Code's documentation says that extensions have "the same permissions as VS Code itself". The publisher is only what the file says.
- **"Install…" and "Uninstall…"** in that page. Each app that was found is listed with the version that it has. A question comes first and names the app. Installing is only offered where the page is, so nobody installs what they haven't been shown.
- **"Extensions"** (`everything do app_extensions`) lists the extensions of all these apps, with "Update…" and "Uninstall…" for the selected ones of one app. The label doesn't begin with "App", as that word in the search means applications.
- **Undo and redo**, also after a restart. What is there is packed again before each change, below the app's state folder. At most 40 files or 1 GiB are kept; a change that needs an older one says that it can't be undone any more.

## The interface

`lua/extensions/extensible.lua`: `list_extensions`, and as functions that a program needn't have `install_file`, `remove_extension`, `update_extension` and `pack_extension` (an installed one as a file that can be installed again, for undo). An extension can say why it can't be changed, and so can the whole program.
`everything/changing_extensions.lua` does the asking, checking and undoing for all of them: it lists before and after, and undoes the difference instead of believing the command. `lua/extensions/vscode_relatives.lua` is VS Code and the three others: they differ only in the name of their command.

Checked on paper, not built:

| Program | Fits |
|---|---|
| GNOME Shell | yes, by `gnome-extensions`: `list`, `info`, `install FILE --force`, `uninstall`. Those below `/usr/share` can't be changed; what is installed counts from the next login; there is no command to update one |
| Firefox, Chromium | only as a list, with one program for each profile. There is no command that installs or removes one, so those functions are missing |

Whether an extension is turned on isn't in the interface: VS Code has no command that tells it.

## VS Code and its relatives

Found by their commands in PATH: `code`, `codium`, `openvscode-server`, `code-server`. Two names for the same file are one program. Not found: `code-insiders`, Flatpak, and a portable one that isn't in PATH.
Where the extensions are is only asked of the command, since a wrapper (`--extensions-dir`), `VSCODE_EXTENSIONS`, `VSCODE_PORTABLE`, `VSCODE_AGENT_FOLDER` and code-server's settings can each move them. Only the default profile is shown.

- Commands: `--list-extensions --show-versions`, `--locate-extension`, `--install-extension FILE --force` (without `--force`, an older version isn't installed, and that run still succeeds), `--uninstall-extension`, `--install-extension ID --force` to update.
- Uninstalling a pack takes its members along; the question names them. One that another needs can't be uninstalled; the app says which.
- An extension installed from a file is left out of the automatic updates, also after an undo.
- Dependencies that are missing are fetched by the program from its marketplace; the question names them.
- **Can't be changed here**, with the reason in the list and in the page: a folder in the Nix store ("managed by Nix"), one that can't be written to, and an extension that is a link to another folder (as home-manager and developers make them; `code` says that it uninstalled such a one, and leaves the link).

## Updates

"Update…" has the program fetch the newest version from its own marketplace. Which updates there are isn't shown: no command tells it, so the app would have to ask a marketplace itself.

- **Open VSX:** its [terms](https://open-vsx.org/documents/terms-of-use.md) (February 11, 2021) don't forbid other programs; each extension has its publisher's license, and addresses can be blocked. It has a [VS Code-compatible interface](https://open-vsx.org/vscode/gallery).
- **Microsoft's marketplace:** its terms, as the documentation of VSCodium and of code-server quotes them: "you may only install and use Marketplace Offerings with Visual Studio Products and Services". The original wasn't read.

It would take: a client for the gallery interface, choosing the marketplace for each program (each can be configured to another), the network only when asked for, and comparing versions with what each program can run.

## Tried

- **VS Code 1.147**, shut in without network, with its own folders for extensions and data, and with extensions made by `lua/packages/vsix.lua`: install, replace by newer and older, undo, redo, both after a restart, uninstall, a pack, a dependency, one for a newer VS Code, an update without network. In the app's window: install, replace, undo, redo, uninstall, the list, a row's page.
- **The other three** only as stand-ins that take the same words.
- **Not tried:** an update that finds a newer version, as that needs the network.
- `lua/everything_tests/extensions_test.lua`: the manifest, and undoing against a made-up program.
