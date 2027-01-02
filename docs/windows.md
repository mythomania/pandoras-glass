# Windows

Written by an agent. What is settled is in settled.md ("Platforms"): no system is the normal case. Code above knows interfaces; Linux and Windows are impls of
them. This says how it's built, and for each thing whether it was seen on Windows 11 (26H2, in a virtual machine without a graphics card, a speaker or a network), only in Wine 11.0, or nowhere.
Wine isn't Windows.

## How it's built

**Paths.** Inside the program a path is what `lua/path.lua` knows: names between "/", and an absolute one starts with "/". On Windows a drive is the first name:
`/C:/Users/me` is `\\?\C:\Users\me`, `/UNC/server/share` is `\\?\UNC\server\share`, and "/" has the drives in it. Only the impl knows the other way of writing it;
`shown(path)` gives it for people and for the arguments of programs. `\\?\` also lifts the limit of 260 characters, and takes names as they are. A name
that Windows can't have (`< > : " \ | ? *`, a control character, a space or a dot at the end) is refused with that as the reason, and never changed silently. Names are
16-bit units there, and half of a pair can stand alone in one. That is written as UTF-8 would write its number, so every file has a name here.

**C.** What Lua needs of Windows comes through one library of ours, `data/c/win/source` (built into `native/windows-x86_64/win.dll`), bound from its header and claims the generic, checked way as
SQLite and tls are. The first plan was to bind Windows' own headers. Reading them works: `lua/bind` read all 5189 functions of mingw-w64's in 3 s. But what is needed most can't be said as claims (c.md):
Windows goes on writing into memory after a call has returned (overlapped reads and writes), calls a program back at any time (a window's messages), and hands out objects
with tables of functions (COM: dragging, composition). Each of these would have been trusted code in Lua instead, and C is the better place for it. The library decides
nothing: it has no rule in it that an impl for another system would need as well. Texts are UTF-8 at its border.
`lua/bind/c_platform.lua` has what a compiler knows and no header says: `long` has 4 bytes, `wchar_t` 2, and a struct goes in a register only if it has 1, 2, 4 or 8 bytes. What is kept
is named by platform (`windows-x86_64`), not by processor.

**Building.** `bin/luajit lua/built_from_source/luajit.lua bin windows-x86_64` and `bin/luajit lua/built_from_source/native.lua native/windows-x86_64 windows-x86_64`, with a cross compiler of MinGW-w64 on any system. What comes out needs nothing but what Windows
has. LuaJIT's manifest makes file names UTF-8, lifts the limit of 260 characters, and has the density of each screen told.

**What has to be shipped**: `bin/*.exe`, `bin/lua` (LuaJIT's own Lua files, for `luajit.exe -jdump` and the like), `native/windows-x86_64`, `lua`, `data` and `lua/bind/from_headers/write_bindings.lua`. Without `data/c/kept/*.windows-x86_64` all bindings are made anew at each start. `bin/pdog.exe` starts the program without a console, with files and folders to open as arguments, and says "Starting Pandora's Glass…" if there is no window after 1.5 s; what goes wrong
is in a message box and in `%LOCALAPPDATA%\pdog\log.txt`.

**Its own folders**: settings in `%APPDATA%\pdog`; state, data and what can be made again below `%LOCALAPPDATA%\pdog`.

**Waiting.** One completion port for all: connections, pipes, folders that change, the ends of programs and what happened to a window arrive there, and `wait` asks it. So there's no limit of 64 sources,
and nothing is asked again and again.

**Processes of our own** (`lua/worker_process.lua`): the ones that wait for a disk and that help a store are the same on both systems (`files/disk_*`, `object_store/store_worker.lua`). Only how they are started and spoken with differs.

**Programs that are shut in** (`lua/windows/commands.lua`, `data/c/win/source/programs.c`). An AppContainer has no files, network or windows of others but what it's given, and a job object ends all that a program started, and holds its
limits. The job also keeps it from the windows of others and the clipboard, which a container alone doesn't. The program is started suspended, and asked whether it is in an AppContainer (TokenIsAppContainer); if not, it's ended before it ran, and the caller is
told. A folder that it may read gets an entry for that container in its access list, which is a change to the user's folder that Linux doesn't need; it's taken away again
at the end. Each container is written down before it's made (`state\containers`, a file that is kept open and names what it changed). If this program is killed in between, the next start clears away exactly those: the entry, the container and the note. What another running program has written down stays.
What has no such wall refuses: nothing runs with all rights because the wall wasn't there. Such a program can still read what Windows lets every container read: Windows' own files, and `HKCU\Software` in the registry.

**What reads pictures and films** (`lua/windows/sandboxed_process.lua`, `data/c/win/source/locked.c`; inside `lua/windows/sandboxed_process_child.lua`, `data/c/shut/source/shut.c`) is LuaJIT anew, shut in further than that:
- Its container is given nothing, and doesn't count as one of "all application packages" either (LPAC), so it can't read the registry.
- It can use nothing of windows (win32k is switched off), start nothing, and load no library that Microsoft hasn't signed once ours are loaded. From then on it can make no code. Its job ends it with this program, and limits its memory.
- It has three handles: the file, only to read and with a place of its own; a pipe; and memory that both have. What isn't a file, such as a picture in a page or a text to be colored, becomes one in the temporary folder, and is gone when it's closed, also if the program is killed. After a power cut it stays.
- It says itself whether all of that is so (`shut_lock`), before it reads the first byte. If one is missing, the picture isn't opened, and the reason is told.
- To read this program's own files, all of them share one right that is made of a name ("pdogProgramFiles"). It's put into the access list of the program's folder at the first start, for good (0.3 s). In `C:\Program Files`, containers can read anyway. Where neither is
  so, as in a folder on `C:\` that an administrator made, nothing is opened.
- Windows starts no container without a profile (ERROR_FILE_NOT_FOUND), but only the start needs it: it's deleted right after, so nothing is left if somebody kills this program.

**Sound** (`lua/windows/sound_lines.lua`, `data/c/win/source/sound.c`): one stream by WASAPI in shared mode, to the speaker that Windows has as its default, also when that becomes another one. `audio_io/mixed_sound_output.lua` mixes into it. The thread that has deadlines is C and takes from a ring of 50 ms.

**Windows** (`data/c/win/source/windows.c`, `lua/windows/{native_window,popup,window,window_events}.lua`) have a thread of their own in the library, as Windows runs loops of its own while one is moved or something is dragged. What
happens is put in a queue that Lua reads in `poll`; the thread wakes the one port. It waits for Lua in only one case, below.
- Pixels go to the window as a copy (`BitBlt`), and to one that isn't opaque with `UpdateLayeredWindow`. Nothing needs the GPU for that. `lua/gpu` needs only a loader for Vulkan, which is `vulkan-1.dll` there.
- Windows sends the pointer to what is behind exactly where such a window has an alpha of 0. So what is empty in a picture lets clicks through, and in a wholly transparent folder all but the things in it. Where the pointer is wanted, 0 becomes 1 of 255, which nobody sees.
- **Nothing is blurred behind a window.** Windows only blurs behind windows that aren't layered (`DWMWA_SYSTEMBACKDROP_TYPE`), with a color of its own mixed in, and without a graphics card it paints them gray, as seen. `can_blur` is false, so the look counts as without it. A second window right below, only for the blur,
  would do it; that needs a computer with a graphics card to look at.
- `DwmFlush` says when the screen can take the next picture. Where it doesn't wait, the time does.
- A window comes back to its place, size, screen (by the name of the monitor) and virtual desktop. Windows says on which desktop a window is, and moves the program's own ones (`IVirtualDesktopManager`), but only once they are shown: so it's hidden from the screen (`DWMWA_CLOAK`) until it has got there.
  A desktop that is gone means the one in front. Nothing that is documented switches desktops; a window that is activated does.
- Popups are windows that never get the keyboard. Windows doesn't place them, so `window/popup_positioning.lua` does, by the rules that Wayland's compositors have. A menu closes when the title bar or another program is pressed.
- What is pinned to an edge and keeps it free is an AppBar. The keyboard can't be kept for oneself (`keyboard_focus_mode = "all"`), and `find_role_error` says that.
- Keys come with what they type. Repeating, dead keys and the choice among layouts are Windows'. Input methods go through IMM32; where their list lies is told, but not the text around the caret.

**The clipboard and dragging** (`data/c/win/source/passing.c`, `lua/windows/{data_exchange,formats}.lua`): both offer types, and the bytes are only made when somebody asks. Then the windows' thread waits for Lua, at most 10 s. `formats.lua` turns
MIME types into what Windows' programs know: text into UTF-16, HTML with its head, lists of files into `CF_HDROP`, .bmp into a DIB, PNG, JPEG, GIF and RTF by their names there; anything else goes by its MIME type. When the last window closes, what is on the clipboard is
handed over to Windows, so it's still there. There's no selection that middle click pastes. Things are only copied by dragging, never moved.

**What is the same.** Interfaces are files of their own that need no impl: `files/file_system.lua`, `event_loop.lua`, `commands/process_runner.lua`, `worker_process.lua`, `terminals/starting.lua`, `window/*`. `lua/platform.lua`
picks the impls. Both systems make a `Computer` (`lua/computer/platform_interface.lua`). What only one of them has is an Optional field there, which the other one has to name as nil, not one that does nothing.

**"Open with"** (`data/c/win/source/open_with.c`): two actions in the command palette add the program to those menus and remove it again. It's only written for this user (`HKCU\Software\Classes\Applications\pdog.exe`), needs no administrator, and never makes the program the one that opens something: that is asked by Windows alone.

**Hidden files.** What has Windows' attribute "hidden" (`desktop.ini`, `AppData`) is treated as names with a dot in front are.

**Colors of code** (`data/c/colors/source/colors.c`) run in the process that reads pictures, so the grammars are loaded before it shuts its last door. What isn't there on Windows: POSIX' regular expressions, for which musl's are built in; and loading a library from memory, so grammars have to be .dll files on the disk.
Where nobody has looked at a grammar, as with a person's own, it isn't loaded: on Linux it's shut in further before that, and here that isn't built.
**The 103 grammars aren't in the repository, only in the download** (below). They have 151 MB, or 12.7 MB packed one by one. `bin/luajit lua/built_from_source/native.lua native/windows-x86_64 windows-x86_64 languages` builds them, packed, in about 3 minutes; without them texts are plain.
Each is unpacked into `%LOCALAPPDATA%\pdog\cache\languages` when a text first needs it (`lua/writing/grammar_unpacker.lua`), by a process of its own. Its SHA-256 has to be the one in `languages/checksums.txt`. That's also looked at once in each run of the program for one that was already there. Those of an older version are removed.

**The trash** is Windows' own, by `IFileOperation`. Its **files are the thing that was listed**: a handle that lets nobody rename or remove it (`open_item_handle`), and NTFS' number, which counts up when it's used again. Two names can't be exchanged in one step there.

**The lens over all windows** (docs/screens.md, "Lenses"): `EnumWindows` says where all windows are, from front to back (`lua/windows/standing.lua`), and `UpdateLayeredWindow` moves the lens and shows its new picture at once. Each message of the pointer comes with where the lens was at that time.
It needs the same density on all screens; otherwise the lens stays inside of one window. Other programs' windows stay clear in it, as on Linux.

## The download

`bin/luajit lua/windows/packaged/package.lua LANGUAGES OUT.zip` makes it, on Linux: one folder with the programs, the libraries, `lua`, `data`, `tools`, the licenses, the grammars, `README.txt` and `checksums.txt` with the SHA-256 of each file. Beside it lies the SHA-256 of the whole. It has 33 MB, and 75 MB unpacked. LANGUAGES is the folder of the packed grammars.
It takes what git has, so what isn't added yet is missing. The same commit gives the same file.

- **It isn't signed.** Windows shows "Unknown publisher" the first time, and the person has to choose "Run". A signature needs a certificate, which costs money each year.
- **Whoever publishes it** has to put the sources of FFmpeg beside it (`data/built_from_source/sources.txt`), as the LGPL wants. Nothing has been published.
- There's no installer, and no entry in the Start menu.
- **The icon** (`data/built_from_source/windows/pdog.ico`) is three cards of clear glass, fanned out, drawn by `lua/windows/packaged/icon.lua`. `lua/built_from_source/luajit.lua` puts whatever is in that file into `pdog.exe`. The icon in the notification area has darker edges, chosen by the user: the picture of 32 pixels in `data/built_from_source/tray.ico`, by the same program.

## What was seen

The download was unpacked with Explorer on Windows 11, with the mark of a file from the internet, and started by a double click, by an account that had no settings of the program.


| | On Windows 11 | Only in Wine | Nowhere |
|---|---|---|---|
| The program | start without a console, folders, texts, data files, saving, looks, the settings, the magnifier over several windows, colors from packed grammars, the icon, dark and light while it runs, quitting and coming back with all windows, also after being killed; files on the command line; "Open with" and its removal | | |
| Files | reading, writing, renaming, new folders, the trash and back, holding | links, second names, alternate data streams, hearing of changes, drives | that links need "developer mode"; names over 260 characters; what is on the disk after a power cut; network shares |
| Shut in | both kinds, see below; what a crash left is cleared away; 200 MB at once are refused where 100 are allowed | that it's refused where there's no AppContainer | |
| Pictures, films | pictures; small ones in folders, also of films; pictures and sound of a film by `video/video_reader.lua` (the program has no player yet, on Linux neither) | | |
| Sound | that time goes on without a speaker | a tone, whole and without a gap | a real speaker, how late it is, choosing another one |
| Network | | names, connections, listening, TLS with Windows' certificates | |
| Windows | half and wholly transparent, moving, resizing with a kept shape, clicks through what is empty in pictures and folders, coming back to their places and virtual desktops | pinned to an edge, popups in popups, density 1.5 | a graphics card; other densities while it runs; a screen that goes; coming back to a second screen |
| Input | pointer, wheel, keys, shortcuts | characters without a key | fingers, input methods, dead keys, AltGr, touchpads |
| Clipboard, dragging | a file dragged onto the desktop, and one from Explorer into a folder | text, HTML, PNG, files and a type of our own between two processes | text and pictures with other programs |

On Windows 11 a program in a container was refused: reading or writing the person's files, making some in their folders or in `Public`, writing what was given for reading, reading this program's memory or ending it, the clipboard, seeing any window, 127.0.0.1 (also with a network), and changing what starts with Windows.

What surprises there:
- **Defender looks at every file that is new to it.** The first start after installing took 10 to 25 s, the first colors half a minute, and the first picture after that, or after the computer was started, up to 30 s. Later a picture takes 0.1 s. So a process that hasn't started yet has 5 minutes, and only one that has started is given up on after 30 s in which it did nothing. What takes longer than 0.6 s to open says "Opening …" (nobody saw that yet on Windows). A new `pdog.exe` is held back before it runs at all, for 18 s once: nothing of ours can say anything then.
- A window that another program starts out of the blue doesn't get the keyboard: Windows only lets it blink in the taskbar.

## Whether shutting in holds on a computer

1. Put the program where it is to be, such as `C:\Users\NAME\AppData\Local\Programs\pdog`.
2. Open a terminal without administrator's rights, go to that folder, and run `bin\luajit.exe lua\windows\packaged\test_sandbox.lua C:/Users/NAME/AppData/Local/Programs/pdog` (with "/").
3. It starts a process just as for a picture, which tries to get out, and says "let" or "refused" for each thing. The last line has to be **"It holds."** "WRONG" is beside each that isn't as it has to be: then Windows' version (`winver`) and all that it said are what we need.
   "Windows can't shut it in" means that no picture is opened there, and nothing is at risk.
4. Open a picture in the program. If it isn't seen, its window says why.
5. For whoever wants to see it with other eyes: the program Process Explorer shows such a process, while a picture is being opened, with the integrity "AppContainer", and in its properties the policies that are on.

Run it again after a large update of Windows.

## What is still to come

| | Would use | |
|---|---|---|
| The lens over screens of different densities | a window of the lens for each, as now | how logical pixels go on from one screen to the next has to be decided |
| Recording sound | WASAPI, too | Windows asks nobody for such programs, so it needs `audio_io/app_recordings.lua` |
| Blur | a second window below, or DirectComposition | above |
| Terminals | ConPTY (`CreatePseudoConsole`) | fits `terminals/starting.lua` |
| Settings | the registry, for which `RegNotifyChangeKeyValue` tells of changes | |
| Services, tasks | the service manager; Task Scheduler (COM) | |
| Notifications, secrets | toasts (WinRT); the credential store (`CredRead`) | |
| Screens | `SetDisplayConfig`; DDC/CI for their light | |
| Screen readers | UI Automation: a provider for each window (COM), of what `ui/atspi.lua` tells | |
| Keys from anywhere | `RegisterHotKey` | |
| The icon in the notification area | `Shell_NotifyIcon`: written (`data/c/win/source/tray.c`, `lua/windows/notification_icon.lua`), but not connected | `win.dll` has to be built anew by the workflow "Build vendored binaries"; then `desktop_tray` in `lua/windows/system.lua` gets the line in its comment. Tried in Wine with a DLL built here and a made-up taskbar: a press, and “Quit” chosen from the menu. How it looks, and that it comes back when Explorer starts anew, was seen nowhere |
| Drawing with the GPU | a DXGI swap chain with DirectComposition | in C, as it's COM |

- Libraries of the system in a process of their own (`lua/apart`) stay on Linux: what they serve there (ALSA, GObject's descriptions, disks) doesn't exist on Windows.
- Small images are only kept for files on the same disk as the program's own folders (`get_storage_properties`).
- Files that are dragged out of a mail program or a browser without lying on the disk (`CFSTR_FILECONTENTS`) aren't read.
- A press on the shadow of a popup is swallowed if another program's window is below it.

**macOS** needs the same list with other names (AppKit windows, `CVDisplayLink`, `NSPasteboard`, kqueue, FSEvents), and what it doesn't have here:
- All about windows has to be on the first thread of the process, and in its loop. Here it's the other way around: the windows' thread is ours and Lua has the first. So either Lua moves to a second thread, or `wait` runs their loop; the second fits `lua/windows/event_loop.lua`.
- No room can be kept free at an edge, and the menu bar on top isn't a part of any window: the program needs a menu there, for which there's no interface yet.
- Shutting in: the sandbox of a signed app, or `sandbox_init`, which is declared deprecated. There is no job object, so what a program started has to be found and ended one by one.
- A program has to be a signed and notarized bundle, or people can't open it. The user is asked before it reads some folders, sees the screen or hears keys from anywhere, and it has to live with a no.
- Two names that differ only in upper and lower case, or in how "é" is written, are the same file, which isn't so on Linux. On Windows only the first of these is so.
- ELF is Mach-O and `long` has 8 bytes: another platform in `lua/bind`, and on Apple's processors arguments without a fixed number go on the stack.

## What still names one system above the interfaces

- `lua/linux/socket_event_loop.lua` gives types to `apart`, `dbus`, `dbus/polled_connection.lua` and `sound`, with descriptors that go along with bytes; `linux/proc_and_sys.lua` to `processes/processes.lua`.
- `lua/apart/*`: libraries of the system as ELF, limits by Landlock. `lua/gpu/drivers.lua`: ELF, glibc's loader, manifests in `/usr/share`.
- `lua/input/*`: xkb keymaps, compose files in `/usr/share/X11`, IBus.
- Paths written out: `media/ffmpeg_live_media.lua`, `pages/chromium.lua`, `pages/webkit.lua`.
- Only on Linux by what they are, so nothing to change: `declarative_configuration/nixos.lua`, `schedules/{systemd_tasks,runit_services,cron_tasks}.lua`, `settings/{gsettings,sysctl}.lua`,
  `programs/{apk,nix_profile}.lua`, `sounds/{alsa_*,pipewire*,pulse_*,jack_*}.lua`, `kernel/*`, `linux/{machine,panels,supplies,netlink}.lua`, `logs/journal.lua`.
