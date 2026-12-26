# Windows

Written by an agent. What the user said about it is in everything.md: no system is the normal case. Code above knows interfaces; Linux and Windows are impls of
them. This says what stood in the way, how it's built, and for each thing whether Wine showed it or only Microsoft's documentation says it. Wine isn't Windows.

## How it's built

**Paths.** Inside the program a path is what `lua/path.lua` knows: names between "/", and an absolute one starts with "/". On Windows a drive is the first name:
`/C:/Users/me` is `\\?\C:\Users\me`, `/UNC/server/share` is `\\?\UNC\server\share`, and "/" has the drives in it. Only the impl knows the other way of writing it;
`shown(path)` gives it for people and for the arguments of programs. `\\?\` also lifts the limit of 260 characters, and takes names as they are. A name
that Windows can't have (`< > : " \ | ? *`, a control character, a space or a dot at the end) is refused with that as the reason, and never changed silently. Names are
16-bit units there, and half of a pair can stand alone in one. That is written as UTF-8 would write its number, so every file has a name here.

**C.** What Lua needs of Windows comes through one library of ours, `tools/win` (built into `native/windows-x86_64/win.dll`), bound from its header and claims the generic, checked way as
rows and tls are. The first plan was to bind Windows' own headers. Reading them works: `lua/bind` read all 5189 functions of mingw-w64's in 3 s. But what is needed most can't be said as claims (c.md):
Windows goes on writing into memory after a call has returned (overlapped reads and writes), calls a program back at any time (a window's messages), and hands out objects
with tables of functions (COM: dragging, composition). Each of these would have been trusted code in Lua instead, and C is the better place for it. The library decides
nothing: it has no rule in it that an impl for another system would need as well. Texts are UTF-8 at its border.
`lua/bind/platforms.lua` has what a compiler knows and no header says: `long` has 4 bytes, `wchar_t` 2, and a struct goes in a register only if it has 1, 2, 4 or 8 bytes. What is kept
is named by platform (`windows-x86_64`), not by processor.

**Building.** `tools/luajit.sh bin windows-x86_64` and `tools/native.sh native/windows-x86_64 windows-x86_64`, with a cross compiler of MinGW-w64 on any system. What comes out needs nothing but what Windows
has. LuaJIT's manifest makes file names UTF-8, lifts the limit of 260 characters, and has the density of each screen told.

**Waiting.** One completion port for all: connections, pipes, folders that change, the ends of programs and what happened to a window arrive there, and `wait` asks it. So there's no limit of 64 sources,
and nothing is asked again and again.

**Processes of our own** (`lua/companions.lua`): the ones that wait for a disk and that help a store are the same on both systems (`files/disk_*`, `things/companion.lua`). Only how they are started and spoken with differs.

**Programs that are shut in.** An AppContainer has no files, network or windows of others but what it's given, and a job object ends all that a program started, and holds its
limits. The program is started suspended, and asked whether it is in an AppContainer (TokenIsAppContainer); if not, it's ended before it ran, and the caller is
told. A folder that it may read gets an entry for that container in its access list, which is a change to the user's folder that Linux doesn't need; it's taken away again
at the end. What has no such wall refuses: nothing runs with all rights because the wall wasn't there.

**Windows** (`tools/win/windows.c`, `lua/windows/{desk,pane,popup,window}.lua`) have a thread of their own in the library, as Windows runs loops of its own while one is moved or something is dragged. What
happens is put in a queue that Lua reads in `poll`; the thread wakes the one port. It waits for Lua in only one case, below.
- Pixels go to the window as a copy (`BitBlt`), and to one that isn't opaque with `UpdateLayeredWindow`. Nothing needs the GPU for that. `lua/gpu` needs only a loader for Vulkan, which is `vulkan-1.dll` there.
- `DwmFlush` says when the screen can take the next picture. Where it doesn't wait, the time does.
- Popups are windows that never get the keyboard. Windows doesn't place them, so `window/placing.lua` does, by the rules that Wayland's compositors have. A menu closes when the title bar or another program is pressed.
- What is pinned to an edge and keeps it free is an AppBar. The keyboard can't be kept for oneself (`keyboard = "all"`), and `problem_with` says that.
- Keys come with what they type. Repeating, dead keys and the choice among layouts are Windows'. Input methods go through IMM32; where their list lies is told, but not the text around the caret.

**The clipboard and dragging** (`tools/win/passing.c`, `lua/windows/{passing,formats}.lua`): both offer types, and the bytes are only made when somebody asks. Then the windows' thread waits for Lua, at most 10 s. `formats.lua` turns
MIME types into what Windows' programs know: text into UTF-16, HTML with its head, lists of files into `CF_HDROP`, .bmp into a DIB, PNG, JPEG, GIF and RTF by their names there; anything else goes by its MIME type. When the last window closes, what is on the clipboard is
handed over to Windows, so it's still there. There's no selection that middle click pastes. Things are only copied by dragging, never moved.

**What is the same.** Interfaces are files of their own that need no impl: `files/on_disk.lua`, `waiting.lua`, `commands/running.lua`, `companions.lua`, `terminals/starting.lua`, `window/*`. `lua/computer.lua`
picks the impls. What only one system has is a field that's missing on the others (Optional), not one that does nothing.

## What was seen, and what is only documented

Wine 11.0, with everything built as above. "Seen" means that it ran there and did what it should, once.

| | Seen in Wine | Only from Microsoft's documentation |
|---|---|---|
| Files | reading, writing, replacing in one step, status, lists, drives, links, second names, notes about a file (alternate data streams), read-only, names that can't be, a folder in a process of its own, hearing of changes | that links need "developer mode"; that a name is on the disk after a power cut (`MOVEFILE_WRITE_THROUGH`); a folder for one user alone; network shares; paths over 260 characters |
| Programs | words with quotation marks, input and output, an environment, which files changed, ending after a time | the limit of memory; pipes 3 and 4; asking a window to close |
| Shut in | that it is refused, as Wine has no AppContainer | that it works: all of it |
| Network | names, connections, listening, TLS with Windows' own certificates | |
| Windows | an ordinary one, one without a title bar and half transparent, at the density 1 and 1.5, another size; popups in popups with shadows; pinned to an edge, keeping room free, somewhere else and ordinary again; the examples `window` and `controls` with menus; the window's menu | how smooth it is; other densities while it runs; a screen that goes; maximizing; how a title bar looks (the one here had none, by its compositor) |
| Input | pointer, wheel, keys, characters without a key, shortcuts, focus | fingers, input methods, dead keys, AltGr, other layouts, touchpads |
| Clipboard, dragging | between two processes, both ways, with text, HTML, PNG (300 kB), files and a type of our own; a picture that goes along; that it stays after the end | with other programs; pictures from "Print screen" (a DIB) |
| Others | the store, one instance, time and its zone, random bytes, fonts of the system | |

What to look at first on real Windows: shutting in. It writes an entry into the access lists of what a program is given and takes it away afterward. If the computer goes off in between, an entry for a container that's
gone stays, which allows nobody anything.

## What is still to come

| | Would use | |
|---|---|---|
| Sound | WASAPI in shared mode, whose events can wake the port; IAudioClient3 for short delays. Its session gives a volume for each program | the interface is `sound/output.lua`, which takes a socket to PulseAudio today: it has to be cut above that |
| Films, pictures | the same process that is shut in (`locked.process`), in an AppContainer; ffmpeg built for Windows | the largest part that is missing, and it depends on shutting in, which wasn't seen yet |
| Terminals | ConPTY (`CreatePseudoConsole`) | fits `terminals/starting.lua` |
| Settings | the registry, for which `RegNotifyChangeKeyValue` tells of changes | |
| Services, tasks | the service manager; Task Scheduler (COM) | |
| Notifications, secrets | toasts (WinRT); the credential store (`CredRead`) | |
| Screens | `SetDisplayConfig`; DDC/CI for their light | |
| Screen readers | UI Automation: a provider for each window (COM), of what `ui/atspi.lua` tells | |
| Keys from anywhere | `RegisterHotKey` | |
| Drawing with the GPU | a DXGI swap chain with DirectComposition | in C, as it's COM. It belongs to `on-the-card` |

- `luajit.exe` opens a console window if it isn't started from one. A second .exe, linked with `-mwindows`, wouldn't.
- Files that are dragged out of a mail program or a browser without lying on the disk (`CFSTR_FILECONTENTS`) aren't read.
- A press on the shadow of a popup is swallowed if another program's window is below it.

**macOS** needs the same list with other names (AppKit windows, `CVDisplayLink`, `NSPasteboard`, kqueue, FSEvents), and what it doesn't have here:
- All about windows has to be on the first thread of the process, and in its loop. Here it's the other way around: the windows' thread is ours and Lua has the first. So either Lua moves to a second thread, or `wait` runs their loop; the second fits `turns`.
- No room can be kept free at an edge, and the menu bar on top isn't a part of any window: the program needs a menu there, for which there's no interface yet.
- Shutting in: the sandbox of a signed app, or `sandbox_init`, which is declared deprecated. There is no job object, so what a program started has to be found and ended one by one.
- A program has to be a signed and notarized bundle, or people can't open it. The user is asked before it reads some folders, sees the screen or hears keys from anywhere, and it has to live with a no.
- Two names that differ only in upper and lower case, or in how "é" is written, are the same file, which isn't so on Linux. On Windows only the first of these is so.
- ELF is Mach-O and `long` has 8 bytes: another platform in `lua/bind`, and on Apple's processors arguments without a fixed number go on the stack.

## What is taken for granted today

- `lua/bind/raw.lua`: memfd, `/proc/self/fd`, errno. `library_file.lua`: ELF. `declarations.lua`: `long` has 8 bytes. `library.lua`: `__linux__`. `passing.lua`: two calling conventions.
- `lua/linux.lua`, `lua/linux/system.lua`: the only way in. Options name a Wayland `app_id` and shared memory; fontconfig, XDG_*, `/dev/urandom`, PulseAudio.
- `lua/linux/commands.lua`: about 40 files take its types, though they only want "run this and tell me". In these types: descriptors 3 and 4, signals, a user's id.
- `lua/linux/files.lua`: types taken by film, picture, settings, things. In them: rights as bits, `user.*` attributes, links as the only links.
- `lua/linux/sockets.lua`: types taken by dbus, film, picture, sounds. In them: descriptors that go along with bytes.
- `lua/linux/terminal_programs.lua`, `helper.lua`, `machine.lua`: types taken by terminals, things and running.
- `lua/window/*`: was an impl for Wayland and the interface in one file; now it is only the interface, and Wayland is in `lua/wayland`. `lua/ui`, `lua/loose` and `lua/screens` take types from it.
- `lua/locked/*`: seccomp and Landlock; `lua/film` and `lua/picture` take its types.
- `lua/apart/*`: libraries of the system as ELF, limits by Landlock. `lua/gpu/drivers.lua`: ELF, glibc's loader, manifests in `/usr/share`.
- `lua/input/*`: xkb keymaps, compose files in `/usr/share/X11`, IBus. `lua/text/fontconfig.lua`: the fonts of the system.
- Paths written out: `documents/tree_sitter.lua`, `media/ffmpeg_live.lua`, `pages/chromium.lua`, `pages/webkit.lua`, `loose/start.lua`.
- Only on Linux by what they are, so nothing to change: `declared/nixos.lua`, `schedules/{systemd_tasks,runit_services,cron_tasks}.lua`, `settings/{gsettings,sysctl}.lua`,
  `programs/{apk,nix_profile}.lua`, `sounds/{alsa_*,pipewire*,pulse_*,jack_*}.lua`, `kernel/*`, `linux/{machine,panels,supplies,netlink}.lua`, `logs/journal.lua`.
