# Installed software, and what changing it would take

The first step: one list of what is installed, from every source, and (below) what changing it would take. Nothing here installs, removes or updates.

## What is built

"Installed software" in the search opens one list over all sources, shown by the list machinery as "Running programs" is ([lists.md](lists.md)): name with icon, version, source, size, when installed, and whether a person asked for it. It filters by source and by "Installed as" (requested, dependency), and the typed search finds its rows by name. An opened row is a page: what it is, its files and its settings as links into those folders, its running processes as links into "Running programs", the software that needs it and that it needs as links to their rows, and what installing, updating and removing through its source needs.

### A source

`lua/software/software_source.lua` is the interface: a table with functions, one implementation per source, none special.

- `list(told)`: the installed packages. Each has a key, a name, and as far as the source says: version, a description, size, when installed, whether a person asked for it (`true`), it was pulled in (`false`) or the source doesn't say (`nil`), whether that is a guess, where it came from, its folders, its settings folder, the keys of what it needs.
- `find_owner(path)`: the package a file belongs to. The join below rests on it.
- `list_updates`: what can be updated. No source has it yet: none can say without its tool or the network, and both are outside this step.
- `install`, `remove`, `update`: `nil` when the source can't, or what it needs: administrator rights, a declaration to edit, a restart (of the app, the session, the computer). These are only stated and shown; nothing acts on them.

Every source takes a root that stands before the system's paths, as `--root` of dpkg, pacman and apk does. The app reads it from `PDOG_SYSTEM_ROOT`, which is for trials: the made-up system below is a root.

### The sources, and how far each was tried

| Source | Module | What it reads | Tried on |
|---|---|---|---|
| NixOS system | `software/nix.lua` | `/run/current-system` and `/run/current-system/sw` (links only), and from `/nix/var/nix/db/db.sqlite` the tables `ValidPaths` (path, registration time, size) and `Refs`, read-only | this computer, and made-up |
| NixOS user packages | the same | `/etc/profiles/per-user/USER`, and the same database | made-up only in code path; this computer has none |
| Nix profile | the same | what `~/.nix-profile` leads to, its `manifest.json` (or the `outPath`s of `manifest.nix`), and the same database | this computer, and made-up |
| Flatpak (system, user) | `software/flatpak.lua` | in `/var/lib/flatpak` and `$XDG_DATA_HOME/flatpak`: `app` and `runtime` `/ID/ARCH/BRANCH/active/` with `metadata` and `deploy`, and `repo/config` for a remote's address; `~/.var/app/ID` as the settings | the user installation of this computer, and a made-up system installation |
| dpkg (apt) | `software/dpkg.lua` | `/var/lib/dpkg/status`, `/var/lib/dpkg/info/NAME[:ARCH].list`, `/var/lib/apt/extended_states` | made-up only |
| pacman | `software/pacman.lua` | `/var/lib/pacman/local/NAME-VERSION/desc` and `files` | made-up only |
| apk | `software/apk.lua` | `/lib/apk/db/installed` (or `/usr/lib/apk/db/installed`), `/etc/apk/world` | made-up only |
| Files only | `software/unmanaged_apps.lua` | the desktop entries in `$XDG_DATA_HOME/applications` whose program exists and that no package has: AppImages (ELF with "AI" at bytes 9 and 10) and unpacked folders | this computer, and made-up |
| rpm (dnf, zypper), Snap, Homebrew, winget, MSI, Steam and other shops, pipx, cargo, npm | none | | described only, below |

"Made-up" is the system that `data/tests/software/trial_root.js` writes: a root with a Nix store and database, a system and a profile, a Flatpak installation, a dpkg, a pacman and an apk database, programs that are only files, and settings, all with invented names. The records of dpkg, pacman and apk were written by that script from what I know of the formats, by the same person who wrote the readers: they agree with each other, which doesn't show they agree with a real system. Not one of the three was run against a database that its own tool wrote.

Why rpm isn't written: since rpm 4.16 the database is SQLite (`/var/lib/rpm/rpmdb.sqlite`, or `/usr/lib/sysimage/rpm/`), with each package as one binary header in the table `Packages`. Reading it needs a reader for that header format, and nothing here could be tried against a real one. Older systems have Berkeley DB or ndb files. (All of this paragraph is from memory.) Snap is described only as its state is `/var/lib/snapd/state.json`, readable by root only (memory). Steam's installed games are already read by `lua/games/steam.lua`; they aren't in this list yet.

On this computer, read-only and without privileges, the list has about 2,800 rows from four sources (the NixOS system, a Nix profile, the user's Flatpak installation, programs that are only files); about 250 are asked for by a person and the others pulled in. Reading all of it takes 0.2 s to 0.6 s. That is all that was noted of it: which software it is stands nowhere.

### What each source knows, and where it guesses

- **Nix.** A row is a store path of the closure of the system (or profile) that is a folder; single files (units, scripts, patches) are left out. The name and version are split as Nix's `parseDrvName` does: the version begins at the first `-` followed by a digit. The outputs of one package (`-man`, `-dev`, `-lib`, …) are folded into the row of the path without the ending when there is exactly one such path. **Asked for** is certain for what a profile's manifest lists and for a package that the NixOS configuration names (next section). Otherwise it is a guess from links, and the row says so ("Requested (a guess)", and "Yes" in the column "Guessed"): what the environment `sw` (or the profile) links into directly, through nested environments four deep, counts as asked for; everything else in the closure as pulled in. That is nearly `environment.systemPackages` plus what NixOS modules add. **Installed** is the path's registration time in the database: when it came into the store, which is earlier than when it came into the system if something else needed it first. **Size** is the path's own, not its closure's. Needs come from `Refs`.
- **Flatpak.** An app is asked for; a runtime or extension is pulled in if an installed app or runtime names it, and has no mark otherwise (it is left over, or was installed by hand: Flatpak doesn't keep which). The name, summary and version come from the `deploy` file, a GVariant of type `(ssasta{sv})`: the layout is from memory of Flatpak's source and was checked only by what it gives on this computer's installation (every origin and version plausible; 2 of 12 sizes outside 100 kB to 100 GB, which small extensions can be). It was not compared with `flatpak list`.
- **dpkg.** Packages whose status is `install ok installed`. Pulled in when `extended_states` says `Auto-Installed: 1`. Installed is the changed time of the package's `.list` file, which a later upgrade also sets. Needs are the first alternative of `Pre-Depends` and `Depends` that is installed, through `Provides`.
- **pacman.** `%REASON%` 1 is pulled in. Needs through `%PROVIDES%`.
- **apk.** Asked for is being in `world`. The database has no install time. The letters of the database's lines are from memory.
- **Files only.** Asked for, always. Installed is the file's changed time. The folder of an unpacked program is a guess: the folder above `bin`, or the program's own folder, unless it is one that many share.

### The NixOS configuration

The user, asked whether the app may read the NixOS configuration to know what was asked for: "sure". `lua/software/nixos_configuration.lua` reads it as text, for the NixOS sources only; the list and the other sources know nothing of it beyond "this is a guess". Nix is a language and the app has no evaluator, so this is what a file reader can know and no more.

**Where it looks.** Nothing on a running NixOS system records where it was built from. So, in this order:

1. `/run/current-system/configuration.nix`: the copy NixOS keeps of the file the system was built from, where `system.copySystemConfiguration` is on (memory). Only that one file is copied; what it imports is taken from `/etc/nixos`.
2. `/etc/nixos/flake.nix`, else `/etc/nixos/configuration.nix`: what `nixos-rebuild` builds from unless told otherwise (memory).

From there it follows files written as paths: the entries of `imports = [ … ]`, of a flake's `modules = [ … ]`, and `import ./file.nix`; a folder is its `default.nix`. If any file read under `/etc/nixos` was changed after the running system came into the store, the whole configuration is set aside: the system that runs was built from something else. A configuration elsewhere (a flake in a home folder handed to `nixos-rebuild --flake`) is not found.

**What it takes from the files.** The lists written out for `environment.systemPackages` (the system's source), and `users.users.NAME.packages` and `home-manager.users.NAME.home.packages` (the source of that user's packages), also inside nested sets, `with pkgs;`, `++`, `lib.optionals c [ … ]`, `lib.mkIf c { … }`. Comments and strings are skipped. Of each list, the entries that are plain names: `firefox`, `pkgs.firefox`, `pkgs.kdePackages.kate` give "firefox", "firefox", "kate".

**How a name becomes a row.** A package of the system's closure whose name (the store path's, without version) equals a name from the configuration is asked for, and that is no guess. This also finds a named package that nothing links to.

**What stays a guess.** A package the system links to directly that no name from the configuration matches is still shown as requested, marked as a guess. That is the case for:

- an entry that isn't a plain name: `(pkgs.foo.override { … })`, a call, `inputs.x.packages.${system}.default`, a variable holding a list;
- a name that differs from the store's: `python3Packages.requests` is `python3.12-requests` in the store, `nodejs_22` is `nodejs`;
- a package a module brings: `programs.firefox.enable = true`, `services.…`, a desktop. Which package an option installs is in nixpkgs' modules, which would have to be evaluated;
- NixOS' own defaults, which nobody typed;
- in a profile, the packages of an environment that the manifest lists (home-manager's), as the manifest names only the environment;
- every package, when no configuration is found or it is newer than the system.

So on a configuration that mostly lists packages by name it settles most rows; on one that is mostly modules and flake inputs it settles few. It can be wrong in one way: a name in the configuration that also is the name of a package pulled in by something else, while the named one was not built (a list under a condition that is false), shows that package as asked for.

**Not read:** a standalone home-manager configuration (`~/.config/home-manager`), and anything of the profile's (its manifest already records what was asked for). Not done: running `nix`, `nixos-rebuild` or `nix eval`, and the network; whether the app may is open.

Tried only against a made-up configuration (`data/tests/software/trial_root.js`). In the box, with a plain configuration that imports a second file: a package named plainly is requested; one named only in the imported file, which nothing links to, is requested; one written as an override and one that a module brings are requested with "Yes" under "Guessed" and "Requested (a guess)" in the opened row; text in comments and strings is not taken. In the box without a configuration: requested and dependency as before, every requested NixOS row marked as a guess. Without a window: the same behind a `flake.nix`, and a configuration newer than the system (set aside). Not tried: this computer's configuration (it was not read); the copy in `/run/current-system`; `users.users.NAME.packages` and home-manager's lists (they are read, but the made-up system has no per-user packages to show them on); real configurations in their variety.

### One thing, known from several sides

A program can be known as a package, as a desktop entry, as a running process, and by more than one source. It is one row:

- **A desktop entry belongs to the package that has the entry's file** (after following links). This is exact for Nix (the file is inside the store path), dpkg, pacman and apk (the file is in the package's list of files), and Flatpak (the exported entry links into the app's folder). The entry gives the row its name, description and icon; a package with several shown entries keeps its package name. A package without an entry is a row under its package name.
- **A program that is only a file is no row of its own when a package has that file.** A person's own launcher for a packaged program adds nothing.
- **The same folder in two sources is one row with both sources**, as when the system and a profile both have a store path.
- **A process belongs to the package that has its program file** (`/proc/PID/exe`, which can only be read for the person's own processes). One guess is added: when that package was pulled in and exactly one asked-for package needs it directly, the process is also shown at that one. This is what makes a wrapped program on NixOS (`firefox` running from `firefox-unwrapped`) appear at the row a person knows. It is wrong when the one asking package merely uses a shared program.
- **Settings** are the source's own answer where it has one (Flatpak: `~/.var/app/ID`). Otherwise a folder in `$XDG_CONFIG_HOME` named as the package or the desktop entry, which is a guess by name and shown as "found by name".
- **Not joined:** the same program installed through two sources (a Flatpak and a system package of one editor) is two rows, rightly, as they are two installations. That they are the same project is the mapping question at the end of this page.

### Not built

- Installing, removing, updating; the list of what can be updated.
- Following changes: the list is read when it is opened and when it is asked again, not when a source changes.
- The search matches a row's name, not its package name or description, as for every list.
- In the search, an application, its installed software and its running program are separate results.
- rpm, Snap, Homebrew, winget, MSI, Steam and other shops, pipx, cargo, npm; anything outside Linux.

### Tried, and not

In the box, against the made-up system (21 rows from seven sources, six made-up programs running): "Installed software" typed in the search and opened; the columns and the icons; the filter's choices with their counts, "NixOS system", "dpkg" and "Requested" chosen; a row found by typing part of its name in the search, beside its running program; a row opened by a double click; in its page the link to its files (the folder opens), to its running process (the row of "Running programs" opens) and to a row it needs (that row's page opens, with "Needed by").

Without a window, against this computer: the list and the pages of 40 rows are made without a loss; nothing of it was looked at beyond counts.

Not tried: this computer's software in a window; the link to the settings folder; the list in the tiles view; sorting by another column; "Always open … with this filter" (the filter's chooser calls it "Always open this folder with this filter" here, which is the chooser's text, not this list's); a row whose software is gone when it's opened; a Nix database that is being written while it's read; a system with a real dpkg, pacman or apk database; a system-wide Flatpak installation written by Flatpak; `nix-env` profiles (`manifest.nix`); several thousand rows in a window.

## What installing, removing and updating takes, per source

Design input for the next step. Nothing of this is built. Each fact has the page it comes from; "(memory)" marks what wasn't confirmed on a page when this was written (December 27, 2026). These sites refused automated reading, so their topics are mostly from memory: the Arch wiki, Fedora's docs, the openSUSE wiki, the Alpine wiki, Valve's developer wiki, the Guix manual, Canonical's snap reference.

### NixOS: the system's configuration

- **Install** is adding the package to `environment.systemPackages` in `configuration.nix`; it "will be built or downloaded as part of the system when you run `nixos-rebuild switch`". **Remove** is deleting it there and rebuilding. Some software needs a NixOS module, not a package entry. ([declarative-packages](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/configuration/declarative-packages.section.md))
- `nixos-rebuild switch` builds, makes the result the boot default and applies it to the running system, restarting system services; `test` applies without the boot default; `boot` sets the boot default without applying; `build` only builds. "These commands must be executed as root." User services only get a `daemon-reload`. ([changing-config](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/installation/changing-config.chapter.md))
- **Update** with channels: as root `nixos-rebuild switch --upgrade`, which is `nix-channel --update nixos; nixos-rebuild switch`. `system.autoUpgrade` with `allowReboot = true` reboots only when kernel, initrd or kernel modules changed. ([upgrading](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/installation/upgrading.chapter.md)) With flakes: `nix flake update` rewrites `flake.lock`, then `nixos-rebuild switch --flake <dir>` (memory; the same step for home-manager is at [home-manager: updating](https://nix-community.github.io/home-manager/usage/updating.html)).
- **What can be updated:** there is no list of available updates per package. The new channel or flake inputs have to be fetched, the system evaluated and built or dry-built, and the two closures compared (memory).
- **Restart:** `switch` is live for services; a new kernel or initrd counts after a reboot (follows from the autoUpgrade rule); what a session reads at login needs a new login (memory).
- **The declaration is the truth and has to be edited.** It is `/etc/nixos/configuration.nix` with whatever it imports, or the modules of a flake. It's code in the Nix language (functions, imports, `with`, `mkIf`, lists made by expressions), so the list of packages needn't be a literal list in one file, and editing it by program can't be relied on in general (memory). `nixos-rebuild switch` needs root, evaluates the whole configuration, and builds or downloads.
- **Beside the declaration:** `nix-env`, `nix profile` and, for one use, `nix shell` and `nix run` install without it; the declaration doesn't know of them (memory for `nix shell`).
- **What others do:** nix-software-center can "Install packages to `configuration.nix`" (flakes are a preference), or with `nix profile` or `nix-env`, and can start a program without installing it; it asks for rights with `pkexec` ([nix-software-center](https://github.com/snowfallorg/nix-software-center)). It rewrites the file through an editor of the Nix syntax tree (memory). PackageKit lists a `nix` backend with install, remove, update, get-updates and refresh-cache ([PackageKit's matrix](https://www.freedesktop.org/software/PackageKit/pk-matrix.html)); it works on a Nix profile, not on `configuration.nix`, and NixOS doesn't turn it on (memory).

### Nix profiles, nix-env, home-manager

- `nix profile` has `add`, `remove`, `upgrade`, `list`, `history`, `rollback`, `diff-closures`, `wipe-history`; the manual lists `add`, of which `install` is the older name (memory). It's marked experimental. Profiles are in `$XDG_STATE_HOME/nix/profiles`, linked from `~/.nix-profile`. Once `nix profile` was used, `nix-env` refuses that profile. ([nix profile](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-profile)) No root for one's own profile; builds go through the Nix daemon; `upgrade` resolves flake references again, so it needs the network (memory).
- `nix-env`: `--install` (`-iA attr`), `--uninstall`, `--upgrade`, `--query`, `--rollback`; each change is a generation that the garbage collector keeps ([nix-env](https://nix.dev/manual/nix/latest/command-ref/nix-env)). What can be updated: `nix-env -u --dry-run` after `nix-channel --update` (memory). No root, no restart.
- home-manager: `~/.config/home-manager/home.nix`, option `home.packages`, applied by `home-manager switch` ([configuration](https://nix-community.github.io/home-manager/usage/configuration.html)). Update: `nix-channel --update` or `nix flake update`, then `home-manager switch`; as a NixOS module it's applied by `sudo nixos-rebuild switch` ([updating](https://nix-community.github.io/home-manager/usage/updating.html)). Alone it needs no root (memory). It's a declaration like the system's, with the same problem for editing.
- Guix is the same case: a Scheme file, `guix system reconfigure` as root, `guix install` per user (memory). Fedora Atomic: `rpm-ostree install` and `upgrade` make a new deployment that counts after a reboot; `--apply-live` applies added packages at once ([rpm-ostree handbook](https://coreos.github.io/rpm-ostree/administrator-handbook/)).

### Flatpak

- `flatpak install`, `uninstall`, `update`; the system's installation unless `--user`; `-y` answers yes, `--noninteractive` asks nothing ([flatpak-install](https://man.archlinux.org/man/flatpak-install.1.en)).
- **API:** libflatpak. `FlatpakInstallation` is "the toplevel object that software installers should use", `FlatpakTransaction` installs, updates and removes, `flatpak_installation_list_installed_refs_for_update` lists what has updates ([libflatpak](https://docs.flatpak.org/en/latest/libflatpak-api-reference.html)), against the remote's data as last fetched (memory). The portal `org.freedesktop.portal.Flatpak` only lets an app update itself (memory).
- **Privileges:** the system's installation goes through flatpak's helper with polkit: `org.freedesktop.Flatpak.app-install`, `runtime-install`, `app-uninstall`, `runtime-uninstall`, `install-bundle`, `configure-remote` ask for an administrator in an active session (`auth_admin_keep`); `app-update`, `runtime-update`, `update-remote`, `appstream-update`, `metadata-update` are allowed without asking ([the policy file](https://raw.githubusercontent.com/flatpak/flatpak/main/system-helper/org.freedesktop.Flatpak.policy.in)). `--user` needs nothing (memory).
- **What can be updated:** `flatpak remote-ls --updates`; `--cached` takes local data, so otherwise the remote is asked ([flatpak-remote-ls](https://man.archlinux.org/man/flatpak-remote-ls.1.en)). `flatpak update` without a name updates everything and offers to remove unused runtimes ([flatpak-update](https://man.archlinux.org/man/flatpak-update.1.en)).
- **Restart:** a running app keeps its version until it's started again (memory).

### AppImages and unpacked folders

- Download, `chmod +x`, run; there is no install step ([AppImage quickstart](https://docs.appimage.org/introduction/quickstart.html)). Removing is deleting the file or folder and its desktop entry. An update exists only if the AppImage carries update information (AppImageUpdate, zsync) or the program updates itself. No privileges in the home folder. Nothing records what is installed. (All memory.)

### apt and dpkg

- `apt-get install`, `remove`, `purge`, `autoremove`; `update` fetches the package indexes; `upgrade` never removes or newly installs, `dist-upgrade` may; `-s` simulates; `-y` assumes yes and stops in risky cases ([apt-get](https://manpages.debian.org/trixie/apt/apt-get.8.en.html)). `apt` "may change behavior between versions", so programs use `apt-get` and `apt-cache`; `apt list --upgradeable` ([apt](https://manpages.debian.org/trixie/apt/apt.8.en.html)).
- **API:** PackageKit has an `apt` backend ([matrix](https://www.freedesktop.org/software/PackageKit/pk-matrix.html)); also libapt-pkg and python-apt; dpkg installs one `.deb` without resolving what it needs (memory).
- **Privileges:** root. Through PackageKit, polkit: `org.freedesktop.packagekit.package-install`, `package-remove`, `system-update`, `system-sources-refresh`, `package-install-untrusted` (names from memory).
- **What can be updated** is as of the last `apt update`, which needs the network and root (memory).
- **Restart:** kernel, libc and such create `/var/run/reboot-required`; `needrestart` says which services to restart (memory).

### pacman

- `-S` installs with what is needed, `-R` removes, `-Syu` refreshes and upgrades everything, `-Qu` lists what is out of date and "works best if the sync database is refreshed using -Sy", `-U` installs a file, `--noconfirm`, `-p` only prints; a group's name with `-S` asks which members ([pacman](https://man.archlinux.org/man/pacman.8.en)).
- **API:** libalpm ([libalpm](https://man.archlinux.org/man/libalpm.3.en)); PackageKit has an `alpm` backend. libalpm asks nobody for privileges: its caller is root (memory).
- **What can be updated:** refreshing the system's databases without upgrading leads to partial upgrades, which Arch doesn't support; `checkupdates` (pacman-contrib) refreshes a private copy, with the network and without root (memory).
- **Restart:** an upgraded kernel removes the running one's modules, so reboot (memory).

### dnf and rpm, zypper

- dnf4: `install`, `remove`, `upgrade`, `group install`; `check-update` exits with 100 if there are updates ([dnf](https://dnf.readthedocs.io/en/latest/command_ref.html)). dnf5: `check-upgrade`, the same, with `--json` ([check-upgrade](https://dnf5.readthedocs.io/en/latest/commands/check-upgrade.8.html)); it refreshes expired metadata over the network (memory).
- **API:** dnf5daemon-server is the "D-Bus interface for libdnf5" ([server](https://dnf5.readthedocs.io/en/latest/dnf_daemon/dnf5daemon_server.8.html)): `org.rpm.dnf.v0.SessionManager` (`open_session`), `Base` (`read_all_repos`), `rpm.Rpm` (`list`, `install`, `upgrade`, `remove`), `Goal` (`resolve`, `do_transaction`), `Offline` (`schedule_for_next_boot`), `comps.Group`, `Advisory`, `History` ([D-Bus API](https://dnf5.readthedocs.io/en/latest/dnf_daemon/dnf5daemon_dbus_api.8.html)). PackageKit lists a `dnf5` backend. `rpm -i`, `-e`, `-U` handle single files without resolving (memory).
- **Privileges:** the daemon asks polkit (interactive, two minutes) for `Goal.do_transaction`, enabling and disabling repositories, confirming keys and `.rpm` files from a path or address; queries need none (same page). The command line needs root (memory).
- **Restart:** `--offline` prepares a transaction and `dnf5 offline reboot` runs it in a minimal boot ([offline](https://dnf5.readthedocs.io/en/latest/commands/offline.8.html)), by systemd's offline updates: a link `/system-update`, a boot into `system-update.target`, the update, another boot ([systemd.offline-updates](https://www.freedesktop.org/software/systemd/man/latest/systemd.offline-updates.html)). GNOME Software on Fedora updates system packages this way; `dnf needs-restarting -r` says whether to reboot (memory).
- zypper: `in`, `rm`, `up`, `dup`, `lu` ("List available updates"), `install -t pattern`, `--dry-run`, `--details`; `zypper ps` lists processes that use deleted files; `needs-rebooting` exits with 102; exit 103 means zypper itself was updated and is to be run again; exit 5 means missing privileges ([zypper](https://manpages.opensuse.org/Tumbleweed/zypper/zypper.8.en.html)). API: libzypp, PackageKit's `zypp` backend. Root (memory).

### apk

- `add` and `del` change `/etc/apk/world` and apply it; `update` refreshes the indexes; `upgrade`; `-s` simulates; it asks nothing unless `--interactive` ([apk](https://man.archlinux.org/man/apk.8.en)). What can be updated: `apk list --upgradable` after `apk update` (memory). Root. No PackageKit backend is listed.

### Snap

- `snap install`; `remove` keeps a snapshot of the data unless `--purge`; `refresh --list` shows what the next refresh would update ([snap](https://manpages.debian.org/trixie/snapd/snap.8.en.html)).
- **API:** REST on the socket `/run/snapd.socket`: `POST /v2/snaps/<name>` with `{"action":"install"}`; a change is answered with 202 and an id to ask `GET /v2/changes/<id>` about. Access is open, authenticated or root; others than root use a macaroon or polkit, and the header `X-Allow-Interaction: true` allows a dialog ([snapd REST API](https://snapcraft.io/docs/how-to-guides/snap-development/use-the-rest-api/)). The polkit action is `io.snapcraft.snapd.manage`, and `GET /v2/find?select=refresh` lists what can be refreshed, asking the store (from a search result's summary of snapd's source, not from a documentation page).
- snapd refreshes by itself about four times a day; a running app's refresh waits until it ends; kernel and base snaps need a reboot (memory).

### Homebrew

- `brew install`, `uninstall`, `upgrade`; `brew update` refreshes Homebrew and its formula data; `brew outdated --json`; `--dry-run` ([brew](https://docs.brew.sh/Manpage)). No sudo; some casks ask for an administrator's password; `brew pin` holds a version ([FAQ](https://docs.brew.sh/FAQ)).
- **API:** `https://formulae.brew.sh/api/formula.json`, `cask.json` and a file per item give metadata only ([API](https://formulae.brew.sh/docs/api/)); changes only go through `brew` (memory).

### winget, MSI and "Add or remove programs"

- `winget install`, `uninstall`, `upgrade`, `list`, `export`, `import`. Without administrator rights an installer that needs them brings Windows' prompt; declining fails the install ([winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/)). `--scope user|machine`, `--silent`, `--accept-package-agreements`, `--accept-source-agreements`; a package whose agreement is declined isn't installed ([install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)). `winget upgrade` without a name lists what can be upgraded; `--all`; unknown versions need `--include-unknown` ([upgrade](https://learn.microsoft.com/en-us/windows/package-manager/winget/upgrade)).
- **API:** the WinRT namespace `Microsoft.Management.Deployment`: `PackageManager.InstallPackageAsync`, `UpgradePackageAsync`, `UninstallPackageAsync` with progress; `CatalogPackage.IsUpdateAvailable`; `InstallOptions.PackageInstallScope` and `AcceptPackageAgreements`; the agreements' texts in `CatalogPackageMetadata.Agreements`; results with `RebootRequired` ([PackageManager.idl](https://raw.githubusercontent.com/microsoft/winget-cli/master/src/Microsoft.Management.Deployment/PackageManager.idl)).
- MSI: `msiexec /package x.msi`, `/uninstall x.msi|{ProductCode}`, `/update x.msp`, `/quiet`, `/passive`, `/norestart`, `/promptrestart`, `/forcerestart`; with `/quiet` and no restart option it restarts the computer without warning when needed ([options](https://learn.microsoft.com/en-us/windows/win32/msi/standard-installer-command-line-options)). Exit codes: 3010 done and a restart is required, 1641 done and a restart has begun, 1602 canceled, 1618 another installation is running ([error codes](https://learn.microsoft.com/en-us/windows/win32/msi/error-codes)).
- **What is installed** on Windows: `HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\<ProductCode>` with `DisplayName`, `DisplayVersion`, `Publisher`, `InstallLocation`, `InstallDate`, `EstimatedSize`, `UninstallString` ([Uninstall key](https://learn.microsoft.com/en-us/windows/win32/msi/uninstall-registry-key)); a person's own under the same path in HKCU, 32-bit programs under `WOW6432Node`; other installers write an `UninstallString` of their own, any command; a machine-wide install is elevated by UAC; MSI knows nothing of newer versions (memory).

### Steam and other game shops (all memory)

- `steam://install/<appid>`, `steam://uninstall/<appid>`, `steam://rungameid/<appid>`, `steam://validate/<appid>` ask the running client, which shows its own dialog. `steamcmd +login <user> +app_update <appid> validate +quit` installs or updates without the client. What is installed is `steamapps/appmanifest_<appid>.acf` in each library folder (`lua/games/steam.lua` reads these for the games list). The client updates by its own schedule. No administrator rights on Linux.
- Epic has no Linux client; Legendary, which Heroic uses, has `install`, `uninstall`, `update`, `list-installed --check-updates`. GOG: Heroic uses gogdl; GOG also has installers that work offline. itch: its app drives the `butler` daemon over JSON-RPC. All need an account's login.

### pipx, cargo, npm

- pipx puts each app into an environment of its own and its commands on PATH, "with regular user permissions" ([pipx](https://pipx.pypa.io/stable/)). `pipx install`, `uninstall`, `upgrade`, `upgrade-all`, `list --json`; environments in `~/.local/share/pipx/venvs`; `--global` needs root; no command lists what is outdated (memory).
- `cargo install` builds from source and installs into `$HOME/.cargo/bin`; run again it reinstalls if the installed version "does not appear to be up-to-date"; `cargo install --list` ([cargo-install](https://doc.rust-lang.org/cargo/commands/cargo-install.html)). `cargo uninstall`; the record is `.crates.toml` and `.crates2.json`; it needs a compiler and the network (memory).
- `npm install -g`, `uninstall -g`, `update -g` (memory); `npm outdated` "will check the registry" ([npm-outdated](https://docs.npmjs.com/cli/v11/commands/npm-outdated)). A prefix that belongs to the system gives EACCES without root; npm recommends a version manager or a prefix in the home folder ([EACCES](https://docs.npmjs.com/resolving-eacces-permissions-errors-when-installing-packages-globally)).

## "Install KDE Plasma"

A whole desktop is not one package anywhere, and on no system is it only packages.

- **Debian, Ubuntu:** metapackages. `kde-plasma-desktop` is the minimum, `kde-standard` Debian's usual set, `kde-full` everything, `task-kde-desktop` what a fresh KDE install has; to remove, the task package and then `apt autoremove` ([Debian wiki: KDE](https://wiki.debian.org/KDE)). `tasksel install kde-desktop`; `kubuntu-desktop` on Ubuntu; installing sddm asks by debconf which display manager is the default (memory).
- **Arch:** the group `plasma` has 71 packages, among them `plasma-login-manager` and `sddm-kcm` but not `sddm` ([group plasma](https://archlinux.org/groups/x86_64/plasma/)); `pacman -S plasma` asks which members. `plasma-meta` is a metapackage for the same; `kde-applications` is another group; the display manager is enabled by hand with `systemctl enable` (memory).
- **Fedora:** `dnf5 environment install <env>` installs the groups of an environment ([environment](https://dnf5.readthedocs.io/en/latest/commands/environment.8.html)); the environment is `kde-desktop-environment`, "KDE Plasma Workspaces", also `dnf install @kde-desktop-environment`; the display manager's service may have to be switched (memory). On Fedora Atomic another desktop is another image (`rpm-ostree rebase` to Kinoite), not a group (memory).
- **openSUSE:** `zypper install -t pattern kde` (the patterns' names from memory).
- **Alpine:** `setup-desktop plasma` sets up Wayland with a browser, adds what `plasma-desktop-meta` and `kde-applications-base` need, runs `rc-update add sddm`, and warns if there is no ordinary user ([setup-desktop](https://raw.githubusercontent.com/alpinelinux/alpine-conf/master/setup-desktop.in)).
- **NixOS:** options, not a package: `services.desktopManager.plasma6.enable = true;` and a display manager, for which the wiki shows `services.displayManager.plasma-login-manager.enable = true;`; `environment.plasma6.excludePackages` leaves things out ([NixOS wiki: KDE](https://wiki.nixos.org/wiki/KDE)). `services.displayManager.sddm.enable` is the older choice (memory). Then `nixos-rebuild switch` as root. So here it is an edit of the declaration and nothing else.
- **Flatpak, Snap, Homebrew, winget:** not possible. Flatpak and Snap carry apps in a sandbox, and a desktop session needs a display manager, session files in `/usr/share/wayland-sessions`, system services and PAM and polkit outside of any; Homebrew and winget are for systems whose desktop can't be replaced (memory).
- **Beyond packages, everywhere:** a display manager installed and enabled as a system service, only one of them active; the session chosen on the login screen; at least a logout, in practice a reboot. Removing a desktop leaves what it pulled in unless that is removed too (memory).

So "install KDE Plasma" is a thing of its own kind for the interface: a named set that each source spells differently (metapackage, group, environment, pattern, script, option), plus steps that aren't packages. No source's list of installed packages says "KDE Plasma is installed" as one fact, except where a metapackage is.

## What a person is shown before anything changes

What the established tools show, as the measure for the next step:

- **apt:** the new, upgraded and removed packages, counts, the download size, the change in disk space, and "Do you want to continue? [Y/n]" (memory; the upgraded list and `-s` are in [apt-get](https://manpages.debian.org/trixie/apt/apt-get.8.en.html)).
- **pacman:** "A report of all packages to upgrade will be presented, and the operation will not proceed without user confirmation" ([pacman](https://man.archlinux.org/man/pacman.8.en)): the packages with versions, total download size, total installed size, net upgrade size (memory).
- **dnf:** a table (package, architecture, version, repository, size) by installing, upgrading, removing and dependencies, counts and sizes, "Is this ok [y/N]", and a question before a repository's key is imported (memory).
- **zypper:** new, upgraded and removed packages with sizes, and licenses to confirm ([zypper](https://manpages.opensuse.org/Tumbleweed/zypper/zypper.8.en.html)).
- **Flatpak:** the refs with branch, remote and download size, and each app's new permissions (memory).
- **winget:** the license agreements of the package and the source, which have to be accepted ([install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)); no sizes (memory). **MSI:** the installer's own pages (license, place, features).
- **GNOME Software, KDE Discover:** a page per application with size, license, a choice of source and, for Flatpak, what it may access; updates with versions and changes; a question when a change would remove other packages; "Restart & Update" for offline updates (memory).
- **NixOS:** `nixos-rebuild dry-build` lists what would be built and fetched, `dry-activate` the services that would be stopped, started, restarted or reloaded (memory). `nix store diff-closures` prints a line per package such as `dolphin: 20.08.1 → 20.08.2, +13.9 KiB` ([diff-closures](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-store-diff-closures)); `nvd diff` lists version changes, added packages and the change in closure size ([nvd](https://khumba.net/projects/nvd/)). Both need the new system built or downloaded first (memory).

Together, before a change a person sees: what is added, removed and changed, each with its versions, also what comes along unasked; what gets removed that they didn't name; download size and the change in disk space; where it comes from; what it will be allowed to do (Flatpak) and what they agree to (winget); whether administrator rights are asked for; what has to restart, up to the computer. For a declarative system, in addition: the edit to the declaration itself, as a difference of the file, as that is the change the person makes, and that the rebuild evaluates code.

## The same thing across sources

The user, on one thing (say KDE Plasma) being the same across distributions: "unfortunately :C the best mapping is repology i think and i think their dataset is closed. very sad". What Repology's own pages say, read on December 27, 2026 through a tool that summarizes pages, so the quotes are short and worth reading again before anyone relies on them legally. Nothing is built on it.

**Repology**

- **Code:** GPLv3 or later (the site's footer: "Code licensed under GPLv3+", [repology.org/api](https://repology.org/api); [repology-updater](https://github.com/repology/repology-updater)).
- **Rules** (repology-rules, the hand-kept knowledge of what is the same project): "GPLv3 or later, see COPYING" ([repology-rules](https://github.com/repology/repology-rules)).
- **Data, in the dump and from the API: no license is stated** on any page read: not on the API page, the about page, the requirements page, the updater's README, or the dump's listing ([dumps.repology.org](https://dumps.repology.org/)). The dump's README is about restoring it; its full text wasn't read. No statement of the maintainer on a data license was found; issue titles of repology-updater and repology-webapp were searched, not every issue text, and not the issues of repology-rules.
- The dump exists and is current: daily files of about 2.7 GB compressed, and restoring takes more than 10 GB. So the dataset is published, but without terms; "closed" isn't what the pages say, and "open" isn't either.
- **The API's terms** ([repology.org/api](https://repology.org/api)): "Allowed request rate to the API is no more than 1 request per second." "Bulk (more than 1000 requests per day) requests to the API are discouraged, consider using a database dump." "Bulk clients MUST identify themselves with a custom User-Agent header containing a link to their source code repository with an accessible issue tracker." "Miscomplying clients will be blocked." Bans are real; to be unbanned one files a public issue ([issue 1401](https://github.com/repology/repology-updater/issues/1401)). The maintainer accepted scraping "as long as you do no more than 1 rps and set an unique user-agent header" ([issue 1342](https://github.com/repology/repology-updater/issues/1342)). Planned static exports didn't come: repology-exports was archived in April 2025 ([repology-exports](https://github.com/repology/repology-exports)).
- **Endpoints for the mapping:** `/api/v1/project/<name>` and `/api/v1/projects/`, 200 projects per page.
- **Shipping it, caching it, asking live: the terms don't say.** Nothing is said about redistribution, embedding or caching. Heavy users are sent from the API to the dump, which implies local copies. A mapping shipped inside a program would be without a license, not with a permission; a mapping derived from the rules carries the GPL. Asking live from each person's computer counts as automated requests under the rate and User-Agent rules; whether 1,000 requests a day are per client or per program isn't said. Only a public question to the maintainer settles any of this.
- **What a Repology project is:** packages are joined by name by default, and rules merge others. It takes the source or base package's name: `libogg0`, `libogg-dev`, `libogg-dbg` and `libogg-doc` all belong to `libogg` ([requirements](https://repology.org/docs/requirements)). So a project is an upstream source project, not the package a person would name to install, and the rules have nothing for one project that spans many packages: "KDE Plasma" as a unit isn't something it models (from the rules' README only).

**Other mappings**

- **Wikidata:** the data is CC0 ([licensing](https://www.wikidata.org/wiki/Wikidata:Licensing)). Properties with package names ([WikiProject Informatics/FLOSS](https://www.wikidata.org/wiki/Wikidata:WikiProject_Informatics/FLOSS)): Debian stable P3442, Ubuntu P3473, Arch P3454, AUR P4162, Fedora P3463, Gentoo P3499, openSUSE P7788, Alpine P9045, Mageia P12030, Guix P6765, FreeBSD P7427, NetBSD P7966, OpenBSD P7967, Homebrew formula P8443, Flathub ID P4655, snap P4435, F-Droid P3597, Repology project name P6931. That page has none for nixpkgs, winget or Chocolatey; whether they exist wasn't established. Filled in by volunteers and sparse (memory). Repology reads Wikidata as one of its sources ([issue 936](https://github.com/repology/repology-updater/issues/936)).
- **AppStream component ids:** an id such as `org.kde.gwenview` "must be unique across all distributions and software deployment platforms" ([AppStream](https://www.freedesktop.org/software/appstream/docs/chap-Metadata.html)). It's the same in each distribution's catalog and on Flathub, and each catalog ties it to that distribution's package (memory). Mostly graphical applications; libraries and command-line tools are largely missing (memory). The metadata's license has to be a permissive one. Of everything here, this is the one identifier that the sources themselves already agree on, and installed software carries it: a metainfo file in the package, and Flatpak's ids.
- **Anitya (release-monitoring.org):** people add for a project "the package name under which the project is known in distribution" ([user guide](https://anitya.readthedocs.io/en/stable/user-guide.html)). Code GPL-2.0; no data license stated; mostly Fedora (memory).
- **Debian's upstream metadata (DEP 12):** Repository, Bug-Database, CPE, Registry; nothing that names other distributions' packages ([UpstreamMetadata](https://wiki.debian.org/UpstreamMetadata)).
- **ecosyste.ms packages:** 165 registries, among them Debian, Ubuntu, Fedora, Alpine, Arch, AUR, nixpkgs and Homebrew; code AGPL-3, data CC BY-SA 4.0 ([packages.ecosyste.ms](https://packages.ecosyste.ms/)). Whether it links one project across registries isn't said there; packages carry a repository address that can serve as a key to join by (memory).
- **libraries.io:** code AGPL-3.0; the last open data release is 1.6.0 of January 2020, whose page says CC BY 4.0 in one field and CC BY-SA 4.0 in its text ([Zenodo](https://zenodo.org/records/3626071)); language registries, not distributions (memory).
- **pkgs.org:** indexes 874 repositories; its API is paid; a search per repository, not a mapping ([about](https://pkgs.org/about/), [API](https://pkgs.org/api/)).
- **PURL:** a way to write a package's identity per ecosystem (MIT); no mapping between ecosystems ([purl-spec](https://github.com/package-url/purl-spec)). CPE and SPDX weren't read.

**What a mapping that this project keeps itself would take,** going by how repology-rules is organized ([README](https://github.com/repology/repology-rules)): rules in YAML such as `- { name: etracer, setname: extreme-tuxracer }`, applied in order, matching by name, pattern, repository family, category, version or homepage, and setting the name, a flavor, or flags. Its folders are the hard cases: prefixes and suffixes that a repository adds (`lib32-`); language modules (`perl-*`, `python-*`) with exceptions; renames and different names for one project, a file per letter; different projects with one name, told apart by homepage; version schemes; parallel branches kept apart (`gtk2`, `gtk3`). On top of what Repology solves, a mapping for installing needs what Repology leaves out: which binary package a person means (not the source package), versioned names (`python3.12` and `python3`), and sets such as a desktop, which are a different thing per source (above). That is a standing editorial effort over tens of thousands of names, which is why there is one Repology. The cheaper start that the sources already give: AppStream ids for applications, Wikidata's properties (CC0) where filled, and equal names as the default, each marked as what it is.

## Not established

- Any license or statement on redistribution for Repology's data; the full text of the dump's README; whether the API's daily threshold counts per client.
- Wikidata: how many items have these properties, and whether nixpkgs or winget have one.
- Anitya's data terms; ecosyste.ms' rate limits.
- PackageKit's polkit action names and snapd's (from memory or search summaries).
- Everything marked "(memory)" above.
