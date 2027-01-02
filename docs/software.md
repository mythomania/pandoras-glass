# Installed software

"Installed software" (`pdog do installed_software`) is one list of what is installed, from every package manager that can be read. It is read-only: nothing installs, removes or updates. It runs no package manager and doesn't use the network, so it can't list available updates.

It opens with what was requested and what no package manager records either way; taking the filter off shows the dependencies too. It follows installs, removals and updates. A row's page lists what the software needs and what needs it (directly, not what those need in turn).

Code, in `lua/packages/`:

- `installed_package_reader.lua` is the interface of one package manager's reader, implemented by the `*_installed_package_reader.lua` files. Each is given a `files.restricted_file_reader` for its own directories.
- `installed_software_listing.lua` joins them into the rows of `installed_software_rows.lua`.
- `pdog/startup/installed_software_worker.lua` is a process that does all the reading, so that the window isn't blocked; `installed_software_listing_server.lua` and `remote_installed_software_listing.lua` carry the rows to the app. A worker process gets no environment, so the app passes the variables it needs as arguments.
- `pdog/viewers/installed_software.lua` is a row's page.

A change is noticed by looking at the modification times of the package managers' records every 2 s while something follows the list.

## Trying it

- `PDOG_SYSTEM_ROOT` is put before the system's paths, like `--root` of dpkg, pacman and apk. The user's own folders still come from the environment.
- `bun data/tests/software/trial_root.js ROOT HOME DATA_HOME CONFIG_HOME [CONFIGURATION]` makes a made-up system to point it at. The script's header explains the arguments and what else to set.
- There are no automated tests.

## What has been verified

- On a real NixOS computer, without a window: the NixOS system, a Nix profile, a user Flatpak installation and programs that are only files. That was about 2,800 rows, about 250 of them requested by the user, read in 0.2 s to 0.6 s.
- Only against made-up data: system Flatpak, dpkg, pacman, apk. The same author wrote that data and the readers, from memory of the formats, so their agreement shows nothing about real systems.
- Never run: NixOS user packages (the made-up system has none), `nix-env` profiles (`manifest.nix`), the configuration copy in `/run/current-system`, real NixOS configurations, reading a Nix database while it's being written.
- Flatpak's `deploy` file is decoded as the GVariant type `(ssasta{sv})`. The output was plausible but not compared with `flatpak list`.
- In a window, only the made-up system was tried, in a headless sway: the list with its default filter, a row's page with its needs, files and running process, and the list following an added dpkg package and a removed Flatpak runtime. Not tried there: "Needed by", the settings link, taking the filter off, the tiles view, sorting by another column, "Always open … with this filter", opening a row whose software is gone, thousands of rows.

## Joining rows

The rules are at the top of `installed_software_listing.lua`. What follows from them:

- One program installed through two sources (a Flatpak and a system package) is two rows on purpose: they are two installations.
- Showing a process at the requested package that wraps its package (`firefox` running from `firefox-unwrapped`) is a guess. It's wrong when that package only uses a shared program.
- A settings folder found by name is a guess and is marked as one.

## The NixOS configuration

The user, asked whether the app may read the NixOS configuration to know what was asked for: "sure".

`nixos_configuration_package_names.lua` reads it as text because the app has no Nix evaluator. So a package that the system links to directly is shown as "Probably requested" when:

- its entry isn't a plain name (an override, a call, a flake input, a variable);
- the configured name differs from the store's (`python3Packages.requests` is `python3.12-requests`, `nodejs_22` is `nodejs`);
- a module brings it (`programs.X.enable`, services, desktops, NixOS defaults);
- a profile only lists the environment that contains it (home-manager);
- no configuration is found, or it is newer than the running system.

One way to be wrong: a package is listed under a false condition, and another package of that name is installed as a dependency. It is shown as requested.

A standalone home-manager configuration (`~/.config/home-manager`) isn't read. Whether the app may run `nix` to evaluate the configuration is open.

## Not built

- Installing, removing, updating; listing available updates.
- Searching by package name or description (only row names match, as in every list).
- One search result for an application, its installed software and its running process.
- Sources for rpm, Snap, Homebrew, winget, MSI, game stores, pipx, cargo, npm; anything outside Linux. For rpm: since 4.16 the database is SQLite (`/var/lib/rpm/rpmdb.sqlite` or `/usr/lib/sysimage/rpm/`) with one binary header per package in the table `Packages`, and older ones are Berkeley DB or ndb; there was no real one to try against. Snap's state (`/var/lib/snapd/state.json`) is readable by root only. Both from memory. Installed Steam games are already read by `lua/games/steam.lua`.

## Design

The user left the design to us ("up to u"). `lua/packages/` replaced `lua/software/`, and will replace `lua/programs/`. Reading what is installed and finding what can be installed have interfaces of their own, so whoever only shows the list can't change anything. Installing, removing, updating and undoing go through [declared state](declared_state.md): each package manager is a `VersionedStateTarget`. The first four are NixOS, apt, Flatpak and winget.

- The list opens with what was requested. Dependencies are shown with the software that needs them.
- Install is offered in the search window, and Uninstall wherever a program is shown. They ask only if other software would be removed or something can't be undone. Settings and data stay unless the person chooses to delete them. Then the files are listed first and go to the trash.
- The permissions of a Flatpak app are shown before installing, and new ones before updating.
- Undoing restores earlier versions while they can still be obtained. It doesn't undo what a program did to its own files, and says so.
- A version can be skipped, and a program kept at its version. Release notes are shown where there are any.
- It is shown if the publisher isn't verified, if the software comes from another source than before, and if it's no longer maintained. The Arch User Repository is searched only after the person turns it on.
- Searching and updating never block the window.
- One action updates everything. A package manager that fails doesn't stop the others.
- The same program from two sources is two results, unless both have the same AppStream ID.

On NixOS there are two actions. Nix profiles aren't used there: "what kind of nixos user uses profile".

- **Try without installing** runs the program as `nix run` does.
- **Install** adds the package to a list in the configuration, such as `environment.systemPackages` or `home.packages`. If there are several, the person chooses one, and it's remembered. The edit is made in a copy and built first. The configuration is written and the system switched only if the build has the package and the person confirms the changed line and what the new system adds, removes and updates. Without a plain list, the configuration is opened instead.
- Uninstall removes the entry the same way, or shows the line that brings the program in, such as `programs.firefox.enable`.
- Undo restores the configuration and the earlier system together, as the next rebuild would otherwise bring the change back.
- Several changes go into one rebuild. Updates are for the whole system only.

On other systems:

- apt, dnf, zypper and apk show all changes before applying them. Arch always updates the whole system. On Fedora Atomic, Flatpak is offered first. Flatpak and Snap are offered on any Linux that has them.
- Windows uses winget, which can't say beforehand what an installer does, so the preview says that it's unknown. macOS uses Homebrew; other apps can only be moved to the trash.

## Installing, removing and updating

Facts for building it, collected December 27, 2026. Linked pages were read; "(memory)" marks what wasn't confirmed.

### Declarative systems

**NixOS**

- Install and remove: edit `environment.systemPackages`, then `nixos-rebuild switch` as root ([declarative-packages](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/configuration/declarative-packages.section.md)). Some software needs a module option instead.
- `switch` applies now and at boot, `test` only now, `boot` only at boot, `build` only builds. User services only get a `daemon-reload` ([changing-config](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/installation/changing-config.chapter.md)).
- Update: `nixos-rebuild switch --upgrade` with channels ([upgrading](https://raw.githubusercontent.com/NixOS/nixpkgs/master/nixos/doc/manual/installation/upgrading.chapter.md)); with flakes, `nix flake update` and `switch --flake` (memory). There is no per-package list of updates: fetch, build or dry-build, and compare closures (memory).
- A new kernel or initrd needs a reboot; what a session reads at login needs a new login (memory).
- The configuration is a program (imports, `mkIf`, computed lists), so editing it by program can't be relied on in general (memory). [nix-software-center](https://github.com/snowfallorg/nix-software-center) edits `configuration.nix` and uses `pkexec`. PackageKit's `nix` backend works on a Nix profile only ([matrix](https://www.freedesktop.org/software/PackageKit/pk-matrix.html); memory).

**Nix profiles and home-manager** (no root for one's own)

- [`nix profile`](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-profile) (experimental): `add` (formerly `install`, memory), `remove`, `upgrade` (needs the network, memory), `list`, `rollback`, `diff-closures`. After it was used on a profile, `nix-env` refuses that profile.
- [`nix-env`](https://nix.dev/manual/nix/latest/command-ref/nix-env): `-iA`, `--uninstall`, `--upgrade`, `--rollback`. Updates: `nix-channel --update`, then `-u --dry-run` (memory).
- home-manager: `home.packages` in `~/.config/home-manager/home.nix`, applied by `home-manager switch`, or by `nixos-rebuild switch` when it's a NixOS module ([updating](https://nix-community.github.io/home-manager/usage/updating.html)). Same editing problem as NixOS.

**Others:** Guix: a Scheme file, `guix system reconfigure` as root, `guix install` per user (memory). Fedora Atomic: `rpm-ostree install` and `upgrade` take effect after a reboot, `--apply-live` applies added packages at once ([handbook](https://coreos.github.io/rpm-ostree/administrator-handbook/)).

### Package managers

**Flatpak**

- `flatpak install`, `uninstall`, `update`; system installation unless `--user`; `--noninteractive` ([flatpak-install](https://man.archlinux.org/man/flatpak-install.1.en)). API: [libflatpak](https://docs.flatpak.org/en/latest/libflatpak-api-reference.html) (`FlatpakTransaction`). The portal only lets an app update itself (memory).
- Updates: `flatpak remote-ls --updates`, with `--cached` for local data only ([man](https://man.archlinux.org/man/flatpak-remote-ls.1.en)).
- System installation: polkit asks for an administrator to install, uninstall or configure remotes, but not to update ([policy](https://raw.githubusercontent.com/flatpak/flatpak/main/system-helper/org.freedesktop.Flatpak.policy.in)). `--user` needs nothing (memory).
- A running app keeps its version until restarted (memory).

**apt and dpkg** (root)

- [`apt-get`](https://manpages.debian.org/trixie/apt/apt-get.8.en.html) `install`, `remove`, `purge`, `autoremove`, `update`, `upgrade` (never removes or newly installs), `dist-upgrade`; `-s` simulates, `-y` answers yes. Programs should use `apt-get`, not [`apt`](https://manpages.debian.org/trixie/apt/apt.8.en.html). Updates: `apt list --upgradeable`, as of the last `apt update` (memory).
- API: PackageKit, with polkit actions `org.freedesktop.packagekit.*` (names from memory); libapt-pkg (memory).
- `/var/run/reboot-required` and `needrestart` say what to restart (memory).

**pacman** (root)

- [`-S`, `-R`, `-Syu`, `-U`](https://man.archlinux.org/man/pacman.8.en); `-p` only prints, `--noconfirm`. `-S <group>` asks which members.
- API: [libalpm](https://man.archlinux.org/man/libalpm.3.en), whose caller must be root (memory); PackageKit.
- `-Qu` lists updates, but refreshing without upgrading leads to unsupported partial upgrades; `checkupdates` refreshes a private copy without root (memory).
- A kernel upgrade needs a reboot (memory).

**dnf and rpm**

- dnf4: `install`, `remove`, `upgrade`; [`check-update`](https://dnf.readthedocs.io/en/latest/command_ref.html) exits 100 if there are updates. dnf5: [`check-upgrade`](https://dnf5.readthedocs.io/en/latest/commands/check-upgrade.8.html), `--json`. The command line needs root to change anything (memory).
- API: dnf5daemon on [D-Bus](https://dnf5.readthedocs.io/en/latest/dnf_daemon/dnf5daemon_dbus_api.8.html) (`org.rpm.dnf.v0`); it asks polkit for transactions, repository changes, keys and local rpm files, not for queries. PackageKit.
- Updates can run at boot: [`--offline`, then `dnf5 offline reboot`](https://dnf5.readthedocs.io/en/latest/commands/offline.8.html). `dnf needs-restarting -r` says whether to reboot (memory).

**zypper** (root; PackageKit or libzypp)

- [`in`, `rm`, `up`, `dup`, `lu`](https://manpages.opensuse.org/Tumbleweed/zypper/zypper.8.en.html) (list updates), `--dry-run`; `zypper ps` lists processes using deleted files. Exit codes: 102 reboot needed, 103 zypper updated itself, run it again; 5 missing privileges.

**apk** (root; no PackageKit backend is listed)

- [`add` and `del`](https://man.archlinux.org/man/apk.8.en) change `/etc/apk/world`; `update`, `upgrade`; `-s` simulates; asks nothing unless `--interactive`. Updates: `apk list --upgradable` (memory).

**Snap**

- [`snap install`, `remove`, `refresh --list`](https://manpages.debian.org/trixie/snapd/snap.8.en.html); `remove` keeps a data snapshot unless `--purge`.
- API: [REST on `/run/snapd.socket`](https://snapcraft.io/docs/how-to-guides/snap-development/use-the-rest-api/); changes are asynchronous (`GET /v2/changes/<id>`); non-root uses polkit (`io.snapcraft.snapd.manage`, from a search summary) and `X-Allow-Interaction: true`.
- snapd refreshes on its own; a running app's refresh waits; kernel and base snaps need a reboot (memory).

**Homebrew**

- [`brew install`, `uninstall`, `upgrade`, `update`, `outdated --json`](https://docs.brew.sh/Manpage). No sudo, though some casks ask for a password. The [web API](https://formulae.brew.sh/docs/api/) only gives metadata.

**winget and MSI**

- `winget install`, `uninstall`, `upgrade` (without a name lists upgrades; `--include-unknown`), `--scope user|machine`, `--silent`, `--accept-package-agreements`, `--accept-source-agreements`; installers that need it raise the administrator prompt ([winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/), [install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install), [upgrade](https://learn.microsoft.com/en-us/windows/package-manager/winget/upgrade)). API: WinRT [`Microsoft.Management.Deployment`](https://raw.githubusercontent.com/microsoft/winget-cli/master/src/Microsoft.Management.Deployment/PackageManager.idl).
- `msiexec /package`, `/uninstall`, `/update`, `/quiet`, `/passive`, `/norestart`. With `/quiet` and no restart option it [restarts the computer without warning](https://learn.microsoft.com/en-us/windows/win32/msi/standard-installer-command-line-options) if needed. [Exit codes](https://learn.microsoft.com/en-us/windows/win32/msi/error-codes): 3010 restart required, 1641 restart begun, 1602 canceled, 1618 another installation running.
- Installed programs: [`HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall`](https://learn.microsoft.com/en-us/windows/win32/msi/uninstall-registry-key); also HKCU and `WOW6432Node`, and other installers put arbitrary commands in `UninstallString` (memory).

**AppImages and unpacked folders:** [no install step](https://docs.appimage.org/introduction/quickstart.html). Remove by deleting the files and the desktop entry; update only through AppImageUpdate information or the program itself (memory).

**Game stores** (memory; account logins needed outside Steam)

- Steam: `steam://install/<appid>` and `steam://uninstall/<appid>` make the client show its dialog; `steamcmd +login <user> +app_update <appid> validate +quit` works without the client.
- Epic has no Linux client; Heroic uses Legendary (`install`, `uninstall`, `update`) and, for GOG, gogdl. itch: the `butler` daemon (JSON-RPC).

**pipx, cargo, npm**

- [pipx](https://pipx.pypa.io/stable/): `install`, `uninstall`, `upgrade`, `list --json`; no root except `--global`; no command for outdated apps (memory).
- [`cargo install`](https://doc.rust-lang.org/cargo/commands/cargo-install.html) builds from source into `~/.cargo/bin`; `--list`, `uninstall`.
- `npm install -g`, `uninstall -g`, [`outdated`](https://docs.npmjs.com/cli/v11/commands/npm-outdated). A system-owned prefix [fails without root](https://docs.npmjs.com/resolving-eacces-permissions-errors-when-installing-packages-globally).

### A whole desktop ("install KDE Plasma")

No source has it as one ordinary package, and it isn't only packages: a display manager has to be installed and enabled (only one active), a session chosen at login, then a logout or reboot. Removing it leaves dependencies behind unless they're removed too (memory). The interface therefore needs a named set that each source spells differently:

- Debian, Ubuntu: metapackages `kde-plasma-desktop` (minimal), `kde-standard`, `kde-full`, `task-kde-desktop` ([wiki](https://wiki.debian.org/KDE)); `kubuntu-desktop` (memory).
- Arch: the [group `plasma`](https://archlinux.org/groups/x86_64/plasma/), which doesn't include `sddm`, or `plasma-meta` (memory); the display manager is enabled by hand (memory).
- Fedora: `dnf install @kde-desktop-environment`; Fedora Atomic: rebase to the Kinoite image (memory).
- openSUSE: `zypper install -t pattern kde` (memory).
- Alpine: [`setup-desktop plasma`](https://raw.githubusercontent.com/alpinelinux/alpine-conf/master/setup-desktop.in).
- NixOS: `services.desktopManager.plasma6.enable` and a display manager such as `services.displayManager.plasma-login-manager.enable` ([wiki](https://wiki.nixos.org/wiki/KDE)).
- Flatpak, Snap, Homebrew, winget: not possible (memory).

### What to show before a change

What is added, removed and changed, with versions, including what the user didn't name; download size and change in disk space; the origin; new Flatpak permissions; licenses to accept (winget, zypper, MSI); whether administrator rights are needed; what has to restart. For a declarative system, also the diff of the configuration file and that rebuilding evaluates code.

On NixOS, `nixos-rebuild dry-build` lists what would be built and fetched, and `dry-activate` which services would change (memory). [`nix store diff-closures`](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-store-diff-closures) and [`nvd diff`](https://khumba.net/projects/nvd/) compare versions, after the new system is built or downloaded (memory).

## Matching packages across sources

Nothing is built. The user, on one thing (say KDE Plasma) being the same across distributions: "unfortunately :C the best mapping is repology i think and i think their dataset is closed. very sad". The Repology pages were read through a summarizing tool: reread them before relying on the terms legally.

**Repology**

- The [code](https://github.com/repology/repology-updater) and the hand-written [matching rules](https://github.com/repology/repology-rules) are GPLv3+.
- The data is published ([daily dumps](https://dumps.repology.org/), about 2.7 GB compressed, over 10 GB restored) and through the [API](https://repology.org/api), but no license for it was found. Redistribution, caching and live queries from users' computers aren't addressed. Not searched: the dump's full README, issue bodies. Only asking the maintainer settles this.
- API terms: at most 1 request per second; over 1,000 a day is discouraged (use the dump); bulk clients must send a User-Agent linking to their source repository and issue tracker, or be blocked. Unsaid: whether the daily count is per client or per program.
- Endpoints: `/api/v1/project/<name>`, `/api/v1/projects/` (200 per page).
- A Repology project is an upstream source project, not the package a user would install: `libogg-dev` and `libogg-doc` are both `libogg` ([requirements](https://repology.org/docs/requirements)). It has no sets such as "KDE Plasma".

**Other data**

- AppStream component IDs (`org.kde.gwenview`) are [unique across distributions](https://www.freedesktop.org/software/appstream/docs/chap-Metadata.html) and Flathub, and installed packages carry them. This is the one identifier the sources already share. Mostly graphical applications (memory).
- Wikidata is [CC0](https://www.wikidata.org/wiki/Wikidata:Licensing) and has [package-name properties](https://www.wikidata.org/wiki/Wikidata:WikiProject_Informatics/FLOSS) for most distributions, Homebrew, Flathub and snap; none for nixpkgs or winget listed there. Sparse (memory).
- [ecosyste.ms](https://packages.ecosyste.ms/): 165 registries including the distributions, data CC BY-SA 4.0; whether it links a project across them is unknown, as are its rate limits.
- Not useful enough: [Anitya](https://anitya.readthedocs.io/en/stable/user-guide.html) (no data license, mostly Fedora), libraries.io (language registries, last open [data](https://zenodo.org/records/3626071) 2020), [pkgs.org](https://pkgs.org/api/) (paid, no mapping), [PURL](https://github.com/package-url/purl-spec) and [DEP 12](https://wiki.debian.org/UpstreamMetadata) (no cross-distribution names). CPE and SPDX weren't checked.

**Keeping our own mapping** is a standing editorial effort over tens of thousands of names: prefixes and suffixes, language modules, renames, unrelated projects with one name, parallel versions (`gtk2`, `gtk3`). Installing needs more than Repology solves: which binary package the user means, versioned names (`python3.12`, `python3`) and sets. The cheap start is AppStream IDs, Wikidata where filled, and equal names by default, each marked as such.
