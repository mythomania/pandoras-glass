// Makes a made-up system to try the sources of installed software against (lua/packages/, docs/software.md): a root with the records of Nix, Flatpak, dpkg, pacman
// and apk, and a home with a Nix profile, programs that are only files, and settings. Nothing in it is real software; every name begins with "trial".
//
//   bun data/tests/software/trial_root.js ROOT HOME DATA_HOME CONFIG_HOME [CONFIGURATION]
//
// CONFIGURATION: which NixOS configuration ROOT/etc/nixos has (lua/packages/nixos_configuration_package_names.lua): "plain" (the default): configuration.nix with an import,
//   older than the system. "flake": the same behind a flake.nix. "newer": as plain, but changed after the system was built. "none": no configuration.
//   The configuration names trial-editor (plainly), trial-tool (as an override, which can't be read), trial-zlib (in an imported file; nothing links to it),
//   and turns on a module for trial-browser.
// ROOT: stands before the system's folders (PDOG_SYSTEM_ROOT). HOME, DATA_HOME, CONFIG_HOME: the person's folders ($HOME, $XDG_DATA_HOME, $XDG_CONFIG_HOME).
// All four are made, and must not exist yet. For the desktop's menu: XDG_DATA_DIRS=ROOT/run/current-system/sw/share:ROOT/usr/share
// It prints the programs that can be started to have running processes: PROGRAMS=path path ...
// Needs bun (for SQLite) and a C compiler `cc` or `gcc` on PATH (for programs that only wait).
import { Database } from "bun:sqlite"
import { mkdirSync, writeFileSync, symlinkSync, existsSync, chmodSync, utimesSync } from "node:fs"
import { dirname } from "node:path"
import { deflateSync, crc32 } from "node:zlib"
import { spawnSync } from "node:child_process"

const [ROOT, HOME, DATA, CONFIG, CONFIGURATION = "plain"] = process.argv.slice(2)
if (!CONFIG) throw new Error("usage: trial_root.js ROOT HOME DATA_HOME CONFIG_HOME")
for (const one of [ROOT, HOME, DATA, CONFIG]) if (existsSync(one)) throw new Error(one + " exists")

const put = (path, content, mode) => {
	mkdirSync(dirname(path), { recursive: true })
	writeFileSync(path, content)
	if (mode) chmodSync(path, mode)
}
const link = (to, path) => {
	mkdirSync(dirname(path), { recursive: true })
	symlinkSync(to, path)
}
const folder = (path) => mkdirSync(path, { recursive: true })

// A PNG of one color, 64 pixels square (PNG specification: signature, IHDR, IDAT, IEND, each chunk with its CRC).
const png = (r, g, b) => {
	const chunk = (type, data) => {
		const head = Buffer.alloc(4)
		head.writeUInt32BE(data.length)
		const body = Buffer.concat([Buffer.from(type), data])
		const sum = Buffer.alloc(4)
		sum.writeUInt32BE(crc32(body) >>> 0)
		return Buffer.concat([head, body, sum])
	}
	const header = Buffer.alloc(13)
	header.writeUInt32BE(64, 0)
	header.writeUInt32BE(64, 4)
	header.set([8, 2, 0, 0, 0], 8)
	const row = Buffer.concat([Buffer.from([0]), Buffer.from(Array(64).fill([r, g, b]).flat())])
	return Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10]), chunk("IHDR", header), chunk("IDAT", deflateSync(Buffer.concat(Array(64).fill(row)))), chunk("IEND", Buffer.alloc(0))])
}

// A program that waits until it's ended.
const source = ROOT + "/wait.c"
put(source, "#include <unistd.h>\nint main(void) { for (;;) pause(); }\n")
const waiting = ROOT + "/wait"
const compiler = ["cc", "gcc"].find((one) => spawnSync(one, ["--version"]).status === 0)
if (!compiler || spawnSync(compiler, ["-O1", "-o", waiting, source]).status !== 0) throw new Error("no C compiler")
const program = (path) => {
	mkdirSync(dirname(path), { recursive: true })
	if (spawnSync("cp", [waiting, path]).status !== 0) throw new Error("cp")
	return path
}
const programs = []

// --- Nix: a store, its database, a system and a profile -------------------------------------------------------------
const store = ROOT + "/nix/store"
let count = 0
const paths = []
// A store path. refs: the names of what it refers to.
const stored = (name, size, refs = []) => {
	count += 1
	const hash = count.toString(32).padStart(32, "0").replace(/[eotu]/g, "x")
	const one = { id: count, name, path: "/nix/store/" + hash + "-" + name, full: store + "/" + hash + "-" + name, size, refs }
	paths.push(one)
	return one
}
const libc = stored("trial-libc-2.40-66", 31_000_000)
folder(libc.full + "/lib")
put(libc.full + "/lib/libtrial.so.6", "not a library")
const zlib = stored("trial-zlib-1.3.1", 130_000, [libc])
put(zlib.full + "/lib/libtrialz.so.1", "not a library")
const editor = stored("trial-editor-1.2", 8_400_000, [libc, zlib])
programs.push(program(editor.full + "/bin/trial-editor"))
put(editor.full + "/share/applications/trial-editor.desktop", "[Desktop Entry]\nType=Application\nName=Trial Editor\nComment=Edit made-up texts\nExec=trial-editor %F\nIcon=trial-editor\n")
put(editor.full + "/share/icons/hicolor/64x64/apps/trial-editor.png", png(40, 120, 220))
const editor_man = stored("trial-editor-1.2-man", 21_000)
put(editor_man.full + "/share/man/man1/trial-editor.1", ".TH TRIAL-EDITOR 1\n")
const unwrapped = stored("trial-browser-unwrapped-9.0", 240_000_000, [libc, zlib])
programs.push(program(unwrapped.full + "/lib/trial-browser/trial-browser"))
const browser = stored("trial-browser-9.0", 5_000, [unwrapped])
put(browser.full + "/bin/trial-browser", "#!/bin/sh\nexec " + unwrapped.full + "/lib/trial-browser/trial-browser \"$@\"\n", 0o755)
put(browser.full + "/share/applications/trial-browser.desktop", "[Desktop Entry]\nType=Application\nName=Trial Browser\nGenericName=Web Browser\nExec=trial-browser %U\nIcon=trial-browser\n")
put(browser.full + "/share/icons/hicolor/64x64/apps/trial-browser.png", png(230, 110, 30))
const tool = stored("trial-tool-0.9", 600_000, [libc])
put(tool.full + "/bin/trial-tool", "#!/bin/sh\n", 0o755)
const unit = stored("unit-trial.service", 400)
put(unit.full, "[Service]\nExecStart=/bin/true\n")
// The environment of the system: only links, as buildEnv makes it.
const system_path = stored("system-path", 2_000, [editor, editor_man, browser, tool])
link(editor.full + "/bin/trial-editor", system_path.full + "/bin/trial-editor")
link(browser.full + "/bin/trial-browser", system_path.full + "/bin/trial-browser")
link(tool.full + "/bin/trial-tool", system_path.full + "/bin/trial-tool")
link(editor.full + "/share/applications/trial-editor.desktop", system_path.full + "/share/applications/trial-editor.desktop")
link(browser.full + "/share/applications/trial-browser.desktop", system_path.full + "/share/applications/trial-browser.desktop")
link(editor.full + "/share/icons/hicolor/64x64/apps/trial-editor.png", system_path.full + "/share/icons/hicolor/64x64/apps/trial-editor.png")
link(browser.full + "/share/icons/hicolor/64x64/apps/trial-browser.png", system_path.full + "/share/icons/hicolor/64x64/apps/trial-browser.png")
link(editor_man.full + "/share/man", system_path.full + "/share/man")
const system = stored("nixos-system-trial-26.11", 30_000, [system_path, unit])
link(system_path.full, system.full + "/sw")
put(system.full + "/nixos-version", "26.11.trial\n")
link(system.full, ROOT + "/run/current-system")
// A profile as `nix profile` writes it, with one package and an environment in it, as home-manager's.
const notes = stored("trial-notes-3.4", 1_900_000, [libc])
put(notes.full + "/bin/trial-notes", "#!/bin/sh\n", 0o755)
const term = stored("trial-term-0.5", 4_100_000, [libc])
put(term.full + "/bin/trial-term", "#!/bin/sh\n", 0o755)
const home_path = stored("trial-home-path", 1_000, [term])
link(term.full + "/bin/trial-term", home_path.full + "/bin/trial-term")
const profile = stored("profile", 1_000, [notes, home_path])
link(notes.full + "/bin/trial-notes", profile.full + "/bin/trial-notes")
link(term.full + "/bin/trial-term", profile.full + "/bin/trial-term")
put(profile.full + "/manifest.json", JSON.stringify({ version: 3, elements: {
	"trial-notes": { active: true, priority: 5, attrPath: "legacyPackages.x86_64-linux.trial-notes", originalUrl: "flake:trialpkgs", url: "path:/nowhere", storePaths: [notes.path] },
	"home-path": { active: true, priority: 5, storePaths: [home_path.path] },
} }))
link(profile.full, HOME + "/.nix-profile")
// The database, with the tables and columns that are read (nix: src/libstore/schema.sql).
folder(ROOT + "/nix/var/nix/db")
const db = new Database(ROOT + "/nix/var/nix/db/db.sqlite")
db.run("CREATE TABLE ValidPaths (id integer primary key autoincrement not null, path text unique not null, hash text not null, registrationTime integer not null, deriver text, narSize integer, ultimate integer, sigs text, ca text)")
db.run("CREATE TABLE Refs (referrer integer not null, reference integer not null, primary key (referrer, reference))")
const add = db.prepare("INSERT INTO ValidPaths (id, path, hash, registrationTime, narSize) VALUES (?, ?, ?, ?, ?)")
const refer = db.prepare("INSERT INTO Refs VALUES (?, ?)")
const DAY = 86400, NOW = 1798000000
for (const one of paths) add.run(one.id, one.path, "sha256:0", NOW - one.id * 9 * DAY, one.size)
for (const one of paths) for (const to of one.refs) refer.run(one.id, to.id)
db.close()

// The configuration that the system was made-up to be built from.
if (CONFIGURATION !== "none") {
	const nixos = ROOT + "/etc/nixos"
	const written = [nixos + "/configuration.nix", nixos + "/packages.nix", nixos + "/hardware-configuration.nix"]
	put(written[0], `# Made up. Not this: environment.systemPackages = [ pkgs.trial-libc ];
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./packages.nix
  ];

  networking.hostName = "trial"; /* environment.systemPackages = [ pkgs.trial-libc ]; */
  boot.loader.note = ''
    environment.systemPackages = [ pkgs.trial-libc ];
  '';

  environment.systemPackages = with pkgs; [
    trial-editor
    (trial-tool.override { withTrial = true; })
  ];

  programs.trial-browser.enable = true;

  users.users.trial = {
    isNormalUser = true;
    packages = [ pkgs.trial-term ];
  };
}
`)
	put(written[1], `{ pkgs, lib, ... }:
{
  environment = {
    systemPackages = [ pkgs.trialPackages.trial-zlib ] ++ lib.optionals (1 >= 0) [ pkgs.trial-absent ];
  };
}
`)
	put(written[2], "{ ... }: { fileSystems.\"/\".device = \"/dev/trial\"; }\n")
	if (CONFIGURATION === "flake") {
		written.push(nixos + "/flake.nix")
		put(nixos + "/flake.nix", `{
  inputs.trialpkgs.url = "path:/nowhere";
  outputs = { self, trialpkgs }: {
    nixosConfigurations.trial = trialpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [ ./configuration.nix ];
    };
  };
}
`)
	}
	// Older than every store path, or newer than all of them.
	const when = CONFIGURATION === "newer" ? NOW + DAY : NOW - 400 * DAY
	for (const one of written) utimesSync(one, when, when)
}

// --- Flatpak: the system's installation ------------------------------------------------------------------------------
// `deploy`, a GVariant of type (ssasta{sv}) (lua/packages/flatpak_installed_package_reader.lua says what is in it).
const deploy = (origin, commit, size, named) => {
	const pad = (buffer) => Buffer.concat([buffer, Buffer.alloc((8 - buffer.length % 8) % 8)])
	const wide = (size) => size <= 0xff ? 1 : size <= 0xffff ? 2 : 4
	const number = (value, bytes) => {
		const out = Buffer.alloc(bytes)
		out.writeUIntLE(value, 0, bytes)
		return out
	}
	// With the ends of its members after them, in numbers wide enough for the whole.
	const framed = (body, ends) => {
		let bytes = 1
		while (wide(body.length + ends.length * bytes) > bytes) bytes *= 2
		return Buffer.concat([body, ...ends.map((end) => number(end, bytes))])
	}
	let entries = Buffer.alloc(0)
	const entry_ends = []
	for (const [key, value] of Object.entries(named)) {
		const name = Buffer.from(key + "\0")
		const body = Buffer.concat([pad(name), Buffer.from(value + "\0"), Buffer.from("\0s")])
		entries = Buffer.concat([pad(entries), framed(body, [name.length])])
		entry_ends.push(entries.length)
	}
	const dictionary = framed(entries, entry_ends)
	const first = Buffer.from(origin + "\0"), second = Buffer.from(commit + "\0")
	const installed = Buffer.alloc(8)
	installed.writeBigUInt64BE(BigInt(size))
	const texts = Buffer.concat([first, second])
	const body = Buffer.concat([pad(texts), installed, dictionary])
	// The ends of the subpaths (none), the commit and the origin: the first member's end is last.
	return framed(body, [texts.length, texts.length, first.length])
}
const flatpak = ROOT + "/var/lib/flatpak"
put(flatpak + "/repo/config", "[core]\nrepo_version=1\nmode=bare-user-only\n\n[remote \"trialhub\"]\nurl=https://trialhub.example/repo/\n")
// Flatpak writes this file whenever it installs, updates or removes something.
put(flatpak + "/.changed", "")
const deployed = (kind, id, branch, commit, size, metadata, named) => {
	const at = flatpak + "/" + kind + "/" + id + "/x86_64/" + branch + "/" + commit
	put(at + "/metadata", metadata)
	put(at + "/deploy", deploy("trialhub", commit, size, named))
	folder(at + "/files/bin")
	link(commit, flatpak + "/" + kind + "/" + id + "/x86_64/" + branch + "/active")
	if (kind === "app") link("x86_64/" + branch, flatpak + "/app/" + id + "/current")
	return at
}
const sketch = deployed("app", "org.trial.Sketch", "stable", "a".repeat(64), 96_000_000, "[Application]\nname=org.trial.Sketch\nruntime=org.trial.Platform/x86_64/24.08\ncommand=trial-sketch\n",
	{ "appdata-name": "Trial Sketch", "appdata-summary": "Draw made-up pictures", "appdata-version": "4.2.0" })
programs.push(program(sketch + "/files/bin/trial-sketch"))
put(sketch + "/export/share/applications/org.trial.Sketch.desktop", "[Desktop Entry]\nType=Application\nName=Trial Sketch\nComment=Draw made-up pictures\nExec=flatpak run org.trial.Sketch\nIcon=org.trial.Sketch\n")
put(sketch + "/export/share/icons/hicolor/64x64/apps/org.trial.Sketch.png", png(60, 170, 90))
link("../../../app/org.trial.Sketch/current/active/export/share/applications/org.trial.Sketch.desktop", flatpak + "/exports/share/applications/org.trial.Sketch.desktop")
link("../../../../../../app/org.trial.Sketch/current/active/export/share/icons/hicolor/64x64/apps/org.trial.Sketch.png", flatpak + "/exports/share/icons/hicolor/64x64/apps/org.trial.Sketch.png")
deployed("runtime", "org.trial.Platform", "24.08", "b".repeat(64), 810_000_000, "[Runtime]\nname=org.trial.Platform\nruntime=org.trial.Platform/x86_64/24.08\n", { "appdata-name": "Trial Platform", "appdata-version": "24.08.3" })
deployed("runtime", "org.trial.Platform.Locale", "24.08", "c".repeat(64), 1_200_000, "[Runtime]\nname=org.trial.Platform.Locale\n\n[ExtensionOf]\nref=runtime/org.trial.Platform/x86_64/24.08\n", {})
deployed("runtime", "org.trial.Unused", "23.08", "d".repeat(64), 500_000_000, "[Runtime]\nname=org.trial.Unused\n", {})
folder(HOME + "/.var/app/org.trial.Sketch/config")

// --- dpkg ---------------------------------------------------------------------------------------------------------------
put(ROOT + "/var/lib/dpkg/status", [
	"Package: trial-mail\nStatus: install ok installed\nPriority: optional\nSection: mail\nInstalled-Size: 5120\nArchitecture: amd64\nVersion: 2:7.1-3\nDepends: libtrial1 (>= 1.0), trial-mta | trial-sendmail\nDescription: Made-up mail reader\n Reads made-up mail.\n .\n Second paragraph.\nHomepage: https://mail.trial.example/\n",
	"Package: libtrial1\nStatus: install ok installed\nPriority: optional\nSection: libs\nInstalled-Size: 812\nArchitecture: amd64\nMulti-Arch: same\nVersion: 1.4.2-1\nDescription: Made-up library\n",
	"Package: trial-sendmail\nStatus: install ok installed\nInstalled-Size: 300\nArchitecture: all\nVersion: 8.1\nProvides: trial-mta\nDescription: Made-up mail transport\n",
	"Package: trial-removed\nStatus: deinstall ok config-files\nArchitecture: amd64\nVersion: 0.1\nDescription: Removed, with its configuration left\n",
].join("\n"))
put(ROOT + "/var/lib/dpkg/info/trial-mail.list", "/.\n/usr\n/usr/bin\n/usr/bin/trial-mail\n/usr/share\n/usr/share/applications\n/usr/share/applications/trial-mail.desktop\n/usr/share/icons/hicolor/64x64/apps/trial-mail.png\n")
put(ROOT + "/var/lib/dpkg/info/libtrial1:amd64.list", "/.\n/usr\n/usr/lib\n/usr/lib/libtrial.so.1\n")
put(ROOT + "/var/lib/dpkg/info/trial-sendmail.list", "/.\n/usr\n/usr/sbin\n/usr/sbin/trial-sendmail\n")
put(ROOT + "/var/lib/apt/extended_states", "Package: libtrial1\nArchitecture: amd64\nAuto-Installed: 1\n\nPackage: trial-sendmail\nArchitecture: all\nAuto-Installed: 1\n")
programs.push(program(ROOT + "/usr/bin/trial-mail"))
put(ROOT + "/usr/share/applications/trial-mail.desktop", "[Desktop Entry]\nType=Application\nName=Trial Mail\nComment=Read made-up mail\nExec=trial-mail\nIcon=trial-mail\n")
put(ROOT + "/usr/share/icons/hicolor/64x64/apps/trial-mail.png", png(200, 60, 60))
for (const one of ["trial-mail.list", "libtrial1:amd64.list", "trial-sendmail.list"]) utimesSync(ROOT + "/var/lib/dpkg/info/" + one, NOW - 40 * DAY, NOW - 40 * DAY)

// --- pacman --------------------------------------------------------------------------------------------------------------
const pacman = ROOT + "/var/lib/pacman/local"
put(pacman + "/ALPM_DB_VERSION", "9\n")
put(pacman + "/trial-player-3.1-1/desc", "%NAME%\ntrial-player\n\n%VERSION%\n3.1-1\n\n%BASE%\ntrial-player\n\n%DESC%\nPlays made-up films\n\n%URL%\nhttps://player.trial.example/\n\n%ARCH%\nx86_64\n\n%BUILDDATE%\n1790000000\n\n%INSTALLDATE%\n1795000000\n\n%PACKAGER%\nTrial Packager <packager@trial.example>\n\n%SIZE%\n7340032\n\n%DEPENDS%\ntrial-codec>=1.0\nlibtrialsound.so=2-64\n\n")
put(pacman + "/trial-player-3.1-1/files", "%FILES%\nusr/\nusr/bin/\nusr/bin/trial-player\nusr/share/\nusr/share/applications/\nusr/share/applications/trial-player.desktop\n\n")
put(pacman + "/trial-codec-1.0-2/desc", "%NAME%\ntrial-codec\n\n%VERSION%\n1.0-2\n\n%DESC%\nMade-up codec\n\n%INSTALLDATE%\n1795000000\n\n%PACKAGER%\nTrial Packager <packager@trial.example>\n\n%SIZE%\n1048576\n\n%REASON%\n1\n\n%PROVIDES%\nlibtrialsound.so=2-64\n\n")
put(pacman + "/trial-codec-1.0-2/files", "%FILES%\nusr/\nusr/lib/\nusr/lib/libtrialsound.so.2\n\n")
put(ROOT + "/usr/bin/trial-player", "#!/bin/sh\n", 0o755)
put(ROOT + "/usr/share/applications/trial-player.desktop", "[Desktop Entry]\nType=Application\nName=Trial Player\nExec=trial-player %U\n")

// --- apk -----------------------------------------------------------------------------------------------------------------
put(ROOT + "/lib/apk/db/installed", [
	"C:Q1trialtrialtrialtrialtrialtri=\nP:trial-shell\nV:5.2.37-r0\nA:x86_64\nS:450000\nI:1300000\nT:Made-up shell\nU:https://shell.trial.example/\nL:GPL-3.0-or-later\no:trial-shell\nt:1790000000\nD:so:libc.trial.so.1 /bin/sh\nF:bin\nR:trial-shell\nF:etc/trial-shell\nR:profile\n",
	"C:Q1trialtrialtrialtrialtrialtr2=\nP:trial-musl\nV:1.2.5-r9\nA:x86_64\nS:400000\nI:650000\nT:Made-up C library\nU:https://musl.trial.example/\nL:MIT\no:trial-musl\nt:1789000000\np:so:libc.trial.so.1=1\nF:lib\nR:libc.trial.so.1\n",
].join("\n") + "\n")
put(ROOT + "/etc/apk/world", "trial-shell\n")

// --- Programs that are only files, and the person's own entries ------------------------------------------------------
programs.push(program(HOME + "/Apps/TrialNotes/bin/trial-notes-app"))
put(HOME + "/Apps/TrialNotes/icon.png", png(150, 80, 200))
put(HOME + "/Apps/TrialNotes/README.txt", "Unpacked from an archive.\n")
put(DATA + "/applications/trial-notes-app.desktop", "[Desktop Entry]\nType=Application\nName=Trial Notes\nComment=Notes from an unpacked folder\nExec=" + HOME + "/Apps/TrialNotes/bin/trial-notes-app\nIcon=" + HOME + "/Apps/TrialNotes/icon.png\n")
// The first bytes of an AppImage of type 2; it doesn't run.
const image = Buffer.alloc(4096)
image.set([0x7f, 0x45, 0x4c, 0x46, 2, 1, 1, 0, 0x41, 0x49, 2], 0)
put(HOME + "/Applications/TrialGame-1.8.AppImage", image, 0o755)
put(DATA + "/applications/trial-game.desktop", "[Desktop Entry]\nType=Application\nName=Trial Game\nExec=" + HOME + "/Applications/TrialGame-1.8.AppImage %U\nX-AppImage-Version=1.8\n")
// A person's own launcher for a packaged program: no software of its own.
put(DATA + "/applications/my-editor.desktop", "[Desktop Entry]\nType=Application\nName=My Editor\nExec=" + editor.full + "/bin/trial-editor --new-window\n")
// Settings in folders named as the software.
put(CONFIG + "/trial-editor/settings.ini", "[editor]\nfont=Trial Mono\n")
put(CONFIG + "/trial-mail/accounts.ini", "[account]\nname=made up\n")

console.log("PROGRAMS=" + programs.join(" "))
