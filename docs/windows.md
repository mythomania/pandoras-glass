# Windows

Written by an agent. What the user said about it is in everything.md: no system is the normal case. Code above knows interfaces; Linux and Windows are impls of
them. This says what stood in the way, how it's built, and for each thing whether Wine showed it or only Microsoft's documentation says it. Wine isn't Windows.

## How it's built

**Paths.** Inside the program a path is what `lua/path.lua` knows: names between "/", and an absolute one starts with "/". On Windows a drive is the first name:
`/C:/Users/me` is `\\?\C:\Users\me`, `/UNC/server/share` is `\\?\UNC\server\share`, and "/" has the drives in it. Only the impl knows the other way of writing it;
`shown(path)` gives it for people and for the arguments of programs. `\\?\` also lifts the limit of 260 characters, and takes names as they are. A name
that Windows can't have (`< > : " \ | ? *`, a control character, a space or a dot at the end) is refused with that as the reason, and never changed silently. Names are
UTF-16 there; one that isn't valid UTF-16 can't be written in UTF-8, so it's left out of lists, and the list says how many there were.

**C.** As in c.md: headers (mingw-w64's, public domain, in `data/c/windows`) and claims, from Microsoft's documentation, in `data/c/claims/windows`. `lua/bind/platforms.lua` has
what a compiler knows and no header says: `long` has 4 bytes, `wchar_t` 2, and a struct goes in a register only if it has 1, 2, 4 or 8 bytes. What is kept is named by
platform (`windows-x86_64`), not by processor. A text for `const wchar_t *` is a String in UTF-8 as everywhere, and the wrapper makes UTF-16 of it. Functions that
say why they failed do that with GetLastError instead of errno; the wrappers give it in the same place.

**A little C of ours.** `tools/windows.c`, with a header and claims as rows and tls have. Only what can't be done from Lua: Windows calls back into a program at any
time, and while a person drags or resizes a window it doesn't return to it at all. So each window lives on a thread of its own in C, which writes what happened
into a queue; Lua reads that when it likes, and draws on while a window is dragged. The same for a drag between programs (OLE).

**Waiting.** One event object for all: sockets (WSAEventSelect), pipes (overlapped) and windows set it, and then every source is looked at. So there's no limit of 64
sources, and `watch`, `wake` and `wait` mean what they mean on Linux.

**Programs that are shut in.** An AppContainer has no files, network or windows of others but what it's given, and a job object ends all that a program started, and holds its
limits. The program is started suspended, and asked whether it is in an AppContainer (TokenIsAppContainer); if not, it's ended before it ran, and the caller is
told. A folder that it may read gets an entry for that container in its access list, which is a change to the user's folder that Linux doesn't need; it's taken away again
at the end. What has no such wall refuses: nothing runs with all rights because the wall wasn't there.

**Drawing.** Pixels in memory go to the window with `SetDIBitsToDevice`, as they go to a `wl_shm` buffer on Linux. Nothing needs the GPU for that. `lua/gpu` needs only a
loader for Vulkan, which is `vulkan-1.dll` there.

**What is the same.** Interfaces are files of their own that need no impl; `lua/computer.lua` picks the impls. What only one system has is a field that's missing on the others
(Optional), not one that does nothing.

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
