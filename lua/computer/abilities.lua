-- What a program can use of the computer that it runs on, whichever system that has: the whole of it. linux.system and windows.system each make one, and computer.lua hands it to the
-- program, which hands each part only what that part needs. Whoever holds a Computer holds what is in it, and nothing else gives any of it.
--
-- That a system really has all of this is proven where its table is made (is_whole there: an ability that it hasn't has to be named, as nil). An ability is Optional here if a system
-- hasn't got it: then the program goes without, and there is never one that does nothing instead.
--
--   Computer:
--     graphics: list() -> the graphics cards (gpu.cards); choose(which, told): which of them draws windows, as in linux.card. At first, none does. told(why, was_counted_on): it can't be used. was_counted_on: it has drawn something, or the environment names it;
--       draws(): whether one does now
--     popups: choose(way): how what is beside a window is shown: "by_desktop": as popups, or as parts of the window on a desktop that draws popups above all windows (wayland.placing's
--       popups_over_windows); "popups"; "part_of_window": that wherever the desktop says where windows are. At first "by_desktop"
--     now_ms(): a monotonic clock, milliseconds. unix_time(): seconds since 1970
--     getenv(name) -> an environment variable, or nil. list_environment() -> all of them, as "NAME=value", for handing on to a program that is started
--     memory: bind.memory
--     fonts: text.fonts; fonts.face reads any file it is given the path of
--     glyphs: text.glyphs, for draw.list's replay
--     locale: the person's, such as "ja_JP.UTF-8", or on Windows "ja-JP"
--     stands() -> window.stands' Stands, or nil where the desktop doesn't tell where windows are
--     set_windows_hidden(is_hidden, done): hides all windows of this program, or shows them where they were (linux.desktops' set_hidden). done(whether it worked, why not)
--     problem_with_window(where) -> why no window can be there, by window.places, or nil
--     open_window(opts, where) -> window.window, or nil and why; where: as window.window takes it, nil: an ordinary one; opts: { title,
--       width, height, min_width, min_height } (logical pixels), and touch, bare and floats, as
--       window.window takes it. What
--       arrives for one window ends the wait of another's poll
--     replace_file(path, bytes, may_be_lost) -> true, or nil and why: all of it or nothing (files.on_disk). It waits for the disk
--     saving(told) -> a files.saving, which saves the program's own files without waiting for the disk. told: as it has it, or nil
--     clipboards: linux.clipboards': open(can_start_x11) -> clipboard.system_clipboard's SystemClipboard, or nil if this desktop has none for programs without focus. can_start_x11: XWayland may be started for it
--     open_store(path) -> a keeper of things.store, or nil and why; makes the file, not its directory. What takes long goes on in
--       another process, and while the program waits for something (things.keepers)
--     open_index(path) -> a finding.filing Filed, for finding.indexed. What is in such a file is as private as what it's about, so its directory has
--       to be the user's alone, and belongs into their cache. That one for something on an encrypted or removable disk is wanted, finding.indexed wants to be told (finding.indexes)
--     libarchive: files.libarchive's, with the library of this system (linux.archives)
--     open_database(path) -> a tables.sqlite Asking for an SQLite database that can come from anybody, in processes of its own (linux.databases)
--     place_of(path, directory, staying) -> a finding.indexed Place: what `path` is on, for what is known of it and kept in `directory` (finding.indexed's PlaceOf)
--     sound: sound.output on the user's sound server, which is only looked for when something
--       is played: PULSE_SERVER, or the usual place of PulseAudio and PipeWire
--     open_picture(from, done), read_picture(from, options, done): picture.picture's open and read, for pictures of every kind. write_pictures: a picture.writing, for the formats
--       that need a library of their own
--     model_card: where 3D models are drawn, for model.card_drawer: a process with a graphics card that is only for them
--     limit_models(most_memory, most_ms): the memory (bytes) and the time that reading a 3D model may take from now on
--     read_model(from, done) -> { cancel }: the 3D model of a file, read in a locked process (model.reading's read). from: { path } or
--       { bytes }. done(model, why) is called while the program waits for something. Whoever gets a model closes it
--     pdf: PDF files, and the library for them, which has to be downloaded once (pdf.opening)
--     read_fonts: a font.reading Reader, for font files, not for the fonts of the program
--     font_folder: where fonts are installed for this user alone; nil: they can't be here. (fontconfig reads it, unless its configuration was changed.)
--     open_film(from, done): film.film's open, for films, and files with sound alone. from: { path } or
--       { bytes }. done(film, why) is called while the program waits for something
--     play_film(film, options): film.player's play, with the sound above
--     languages: those of texts that come with it (writing.languages). colorer(list) -> a writing.colorer for these texts, whose grammars run in processes of their own. list(): the languages by now
--     last_commit(at) -> a files.earlier Earlier: what files had in the last commit of their Git repository. at: as disk_folders has it
--     wait(timeout_ms) -> whether something happened: for a program without a window. Until then, or up to
--       timeout_ms (-1: without an end), nothing runs; then what sound, connections and so on have to do.
--       With a window, its poll does this. An error in a handler, such as that of a connection
--     wake(f, time): f is called once when now_ms has reached time, while the program waits for something; nil: it isn't.
--       A function has one time: a new one replaces it
--     addresses(): linux.addresses': those of this machine by which others can reach it
--     web: web.server, which hands things to pages on other devices; it listens only once something is handed out
--     bus(which) -> a new connection to a bus of D-Bus, "session" or "system": a Bus of dbus.service, which hands out single programs.
--       Whether it can be reached shows later: its state, and the problem of each call.
--     network: linux.network, everything outside of this machine and its programs; without the library "tls" nothing secure
--     files: files.on_disk's Files
--     build_page(to) -> a stream to the process that writes the program of the app's web page to that file, or nil and why. It answers as lua/annotated_lua/page_companion.lua says
--     start_converter(quality) -> a stream to a new process that converts pictures (picture.converting_apart), or nil and why. quality: of a JPEG that isn't made from one (1 to 100); nil: the encoder's own. nil: this system has no such processes yet
--     room_for_work() -> how much this computer can do beside: the processors that this program may use, at least 1, and the memory that programs can still take without others being pushed out; nil where the system isn't asked yet
--     own_directory(which) -> the path of a directory that only this program uses, which is there then, or nil and why. which: "state", for what has to
--       last, "cache", for what can be made again, "data", for what people keep with it, or "settings". own_path(which): the same, and it needn't be there
--       Where the system's folder can't be written to, both give the one that stands in for it (files.own_places). own_places: linux.own_places', or nil where nothing stands in
--     move_database(from, to, coming): things.moved_store's, or nil without SQLite
--     home: the path of the person's own directory
--     trash(at) -> files.trash' Trash. at: as disk_folders has it
--     hear_shade(told) -> stop. told(is_dark): whether the desktop is dark, once that is known and whenever it changes; nothing is told where nobody knows
--     applications(folder_at) -> application.Applications: the programs of the desktop's menu, each of which can be started (applications.on_linux). folder_at: on_disk's at.
--       No command can be given: only what the menu's files name
--     installed: commands.installed's Installed, by the PATH that this program was started with. runs_on: the processor that this program is running for, "x86_64" or "aarch64"; nil where nobody needs it
--     terminal_programs() -> terminals.starting's start: runs programs in pseudoterminals, as the user, with all that the user may do
--     commands(wall) -> commands.running's Commands, which starts the programs it's asked to open. wall: the path of bubblewrap, in which each then runs: it reads the system's programs and
--       libraries and what it is handed, and nothing else; nil: they run as the user, with all that the user may do
--     keys() -> keys.keys' Keys: keys that the desktop lets this program have from anywhere, by its portal. Where there is none, following them is interrupted
--     is_lending() -> whether a connection without a window is still needed, as what was copied in the window is on the clipboard: until another program copies something, the program has to go on
--     capturing() -> screens.capturing's Capturing: pictures of the screens, by wlr-screencopy. What it can do here, its describe says
--     hear_stillness(told) -> stop. told(is_still): whether the desktop is set to show fewer animations, after each change; false before the first call
--     zone() -> the time zone of this computer, as a file of the IANA database has it (RFC 9636), for times.zones and schedules.local_times; nil if nobody knows
--     small_looks({ staying, most_bytes }) -> picture.looks' Looks: small pictures of what is on the disk, kept there, or nil and why. staying: files.staying's Staying: which disks stay, as the person says, or nil: nobody said. most_bytes(): so much of what this program made stays
--     power() -> power.power_supply's PowerSupply. room(path) -> how many bytes this user can still write there, or nil. most_followed() -> how many folders all programs of this user together can follow, or nil. Each nil where the system doesn't say it
--     drives(folder_at) -> the disks.disk.Disks of this computer, from UDisks on the system's bus (linux.drives); folder_at(path): the Folder there. The bus is connected at the call
--     process_rows(interval_ms) -> a running.program_rows.Listing of all processes that this user can see (linux.running_rows); interval_ms(): between two times of looking
--     windows(told): told(the windows of all programs: title, process number and application id, as wayland.other_windows has them), or told(nil) where the desktop doesn't say them
--     sound_graph: a sounds.sound_graph.SoundGraph of the user's PipeWire server (sounds.pipewire_graph), which is only looked for when it's first used; its levels come through the
--       server's PulseAudio protocol (sounds.pulse_levels), at the place of `sound`
--     disk_folders(is_low, met) -> { at(path) -> a folder.Folder, close() }: folders.on_disk, with changes that others make. For the part of a program that decides who may reach what.
--       met: folders.on_disk's
--     only_one(name, asked): linux.only_one, for a program that runs once
--     answering(path, came): linux.answering's serve, at which others wait for an answer
--     random(n) -> n random bytes
--     launch_token() -> what the program that started this one gave it, so that its window may come to the front (xdg_activation_v1); nil if nothing
--     accessibility_bus() -> a connection (input.dbus) to the bus of screen
--       readers, for the caller to close; nil if there is none
--     before_waiting(has_closed), collect_for(ms), collect_often(is_so): for giving back memory (computer.garbage). before_waiting: nil if there is little to give back, or a function that goes on
--       with it for so many ms -> whether that was all; has_closed: a window was closed. collect_for: collects garbage for up to so long -> whether everything was looked at. collect_often: for whoever is about to make a lot of it
--     hold_ending(is_held): while it's held, a request to end the program waits
--     open_address(address, told): has the desktop open a web address or the like with the program for it. told(nil), or told(why not)
--     open_with(endings) -> what offers this program in the system's "Open with" for files with these endings, such as "txt md", or nil: is_on(), set(is_on) -> whether that worked, and why not
--     desktop_tray() -> tray.tray's DesktopTray. Whether the desktop shows it isn't known
--     take_screens(told): told(a picture of each screen by its name), or told(nil, why). pick_color(told): the person picks a color anywhere on the screen: told(0xAARRGGBB), or told(nil, why); why is nil if they gave up
local answering = require("linux.answering")
local applications = require("applications.application")
local trays = require("tray.tray")
local archives = require("files.libarchive")
local capturing = require("screens.capturing")
local card_drawer = require("model.card_drawer")
local cards = require("gpu.cards")
local colorers = require("writing.colorer")
local dbus = require("input.dbus")
local disks = require("disks.disk")
local earlier = require("files.earlier")
local filing = require("finding.filing")
local films = require("film.film")
local folders = require("folders.folder")
local folders_on_disk = require("folders.on_disk")
local font_reading = require("font.reading")
local fonts = require("text.fonts")
local glyphs = require("text.glyphs")
local indexed = require("finding.indexed")
local installed = require("commands.installed")
local keys = require("keys.keys")
local languages = require("writing.languages")
local looks = require("picture.looks")
local memories = require("bind.memory")
local model_reading = require("model.reading")
local on_disk = require("files.on_disk")
local own_places = require("files.own_places")
local other_windows = require("wayland.other_windows")
local pdf_opening = require("pdf.opening")
local picture_writing = require("picture.writing")
local pictures = require("picture.picture")
local places = require("window.places")
local players = require("film.player")
local power_supply = require("power.power_supply")
local program_rows = require("running.program_rows")
local raster = require("draw.raster")
local networks = require("net.network")
local running = require("commands.running")
local savings = require("files.saving")
local servers = require("web.server")
local services = require("dbus.service")
local sound_graph = require("sounds.sound_graph")
local sound_output = require("sounds.sound_output")
local sources = require("film.source")
local sqlite = require("tables.sqlite")
local stands = require("window.stands")
local staying = require("files.staying")
local stores = require("things.store")
local streams = require("net.streams")
local system_clipboard = require("clipboard.system_clipboard")
local terminals = require("terminals.starting")
local trashes = require("files.trash")
local windows = require("window.window")

--: local OwnFolder = own_places.OwnFolder
--: Graphics = {
--:   list = Function({}, { List(cards.Card) }),
--:   choose = Function({ String, Function({ String, Boolean }, {}) }, {}),
--:   is_gpu_rendering = Function({}, { Boolean }),
--: }
--: PreviewStoreOptions = { staying = Optional(staying.PermanentDrives), most_bytes = Function({}, { Number }) }
--: RoomForWork = { usable_processors = Number, free_memory_bytes = Optional(Number) }
--: OpenWith = { is_registered = Function({}, { Boolean }), set = Function({ Boolean }, { Boolean, Optional(String) }) }
--: Computer = {
--:   now_ms = Function({}, { Number }),
--:   unix_time = Function({}, { Number }),
--:   zone = Function({}, { Optional(String) }),
--:   random = Function({ Number }, { String }),
--:   memory = memories.Memory,
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:   wait = Function({ Number }, { Boolean }),
--:   create_idle_garbage_collector = Function({ Boolean }, { Optional(Function({ Number }, { Boolean })) }),
--:   collect_garbage_for_ms = Function({ Number }, { Boolean }),
--:   set_frequent_garbage_collection = Function({ Boolean }, {}),
--:   getenv = Function({ String }, { Optional(String) }),
--:   list_environment = Optional(Function({}, { List(String) })),
--:   locale = String,
--:   home_folder_path = String,
--:   own_path = Function({ OwnFolder }, { Optional(String), Optional(String) }),
--:   app_folders = Optional(own_places.AppFolders),
--:   own_directory = Function({ OwnFolder }, { Optional(String), Optional(String) }),
--:   acquire_single_instance = Function({ String, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:   answering = Optional(Function({ String, Function({ String, answering.RequestConnection }, {}) }, { Optional(Function({}, {})), Optional(String) })),
--:   launch_token = Function({}, { Optional(String) }),
--:   set_termination_deferred = Optional(Function({ Boolean }, {})),
--:   build_page = Function({ String }, { Optional(streams.Stream), Optional(String) }),
--:   start_converter = Optional(Function({ Optional(Number) }, { Optional(streams.Stream), Optional(String) })),
--:   room_for_work = Optional(Function({}, { RoomForWork })),
--:   files = on_disk.Files,
--:   replace_file = Function({ String, String, Optional(Boolean) }, { Optional(Boolean), Optional(String) }),
--:   saving = Function({ Optional(Function({ String, Boolean }, {})) }, { savings.Saving }),
--:   disk_folders = Function({ Optional(Boolean), Optional(Function({ String, on_disk.Status }, {})) }, { folders_on_disk.DiskFolders }),
--:   trash = Function({ Function({ String }, { folders.Folder }) }, { trashes.Trash }),
--:   get_storage_properties = indexed.GetStorageProperties,
--:   room = Function({ String }, { Optional(Number) }),
--:   get_max_watched_folders = Function({}, { Optional(Number) }),
--:   drives = Optional(Function({ Function({ String }, { folders.Folder }) }, { disks.Disks })),
--:   last_commit = Function({ Function({ String }, { folders.Folder }) }, { earlier.PreviousVersionSource }),
--:   open_store = Function({ String }, { Optional(stores.StoreManager), Optional(String) }),
--:   open_index = Function({ String }, { filing.IndexFileClient }),
--:   move_database = Optional(Function({ String, String, Function({ String }, {}) }, { Optional(Boolean), Optional(String) })),
--:   open_database = Optional(Function({ String }, { sqlite.DatabaseClient })),
--:   libarchive = Optional(archives.Libarchive),
--:   open_picture = Function({ sources.MediaSource, pictures.ImageOpenedCallback, Optional(pictures.ImageInfo) }, { pictures.Request }),
--:   read_picture = Function({ sources.MediaSource, pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request }),
--:   write_pictures = Optional(picture_writing.Writing),
--:   small_looks = Function({ PreviewStoreOptions }, { Optional(looks.PreviewCache), Optional(String) }),
--:   open_film = Function({ films.VideoSource, films.VideoOpenedCallback }, {}),
--:   play_film = Function({ films.Film, Optional(players.PlayerOptions) }, { players.Player }),
--:   pdf = pdf_opening.Opening,
--:   read_fonts = font_reading.FontReader,
--:   read_model = Optional(Function({ sources.MediaSource, model_reading.ModelReadCallback }, { model_reading.Request })),
--:   limit_models = Optional(Function({ Number, Number }, {})),
--:   model_card = Optional(card_drawer.Card),
--:   languages = List(languages.Language),
--:   colorer = Function({ Function({}, { List(languages.Language) }) }, { colorers.Colorer }),
--:   fonts = fonts.Fonts,
--:   font_folder = Optional(String),
--:   glyphs = glyphs.M,
--:   graphics = Optional(Graphics),
--:   open_window = Function({ windows.WindowOptions, Optional(places.WindowRole) }, { Optional(windows.Window), Optional(String) }),
--:   problem_with_window = Function({ places.WindowRole }, { Optional(String) }),
--:   get_desktop_window_service = Function({}, { Optional(stands.DesktopWindowService) }),
--:   popups = Optional({ choose = Function({ String }, {}) }),
--:   set_windows_hidden = Optional(Function({ Boolean, Function({ Boolean, Optional(String) }, {}) }, {})),
--:   windows = Optional(Function({ Function({ Optional(List(other_windows.Window)) }, {}) }, {})),
--:   take_screens = Optional(Function({ Function({ Optional(Map(String, raster.Image)), Optional(String) }, {}) }, {})),
--:   capturing = Optional(Function({}, { capturing.ScreenCapturer })),
--:   pick_color = Optional(Function({ Function({ Optional(Number), Optional(String) }, {}) }, {})),
--:   clipboards = Optional(system_clipboard.Clipboards),
--:   is_lending = Optional(Function({}, { Boolean })),
--:   keys = Optional(Function({}, { keys.Keys })),
--:   subscribe_to_dark_mode = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   subscribe_to_reduced_motion = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   accessibility_bus = Function({}, { Optional(dbus.Conn) }),
--:   sound = sound_output.SoundOutput,
--:   sound_graph = Optional(sound_graph.SoundGraph),
--:   bus = Optional(Function({ OneOf("session", "system") }, { services.Bus })),
--:   network = networks.Network,
--:   addresses = Function({}, { List(String) }),
--:   web = servers.Server,
--:   open_address = Optional(Function({ String, Function({ Optional(String) }, {}) }, {})),
--:   applications = Optional(Function({ Function({ String }, { folders.Folder }) }, { applications.Applications })),
--:   open_with = Optional(Function({ String }, { Optional(OpenWith) })),
--:   desktop_tray = Optional(Function({}, { trays.DesktopTray })),
--:   installed = Optional(installed.Installed),
--:   cpu_architecture = Optional(String),
--:   commands = Optional(Function({ Optional(String) }, { running.Commands })),
--:   terminal_programs = Optional(Function({}, { terminals.StartTerminalProcess })),
--:   process_rows = Optional(Function({ Function({}, { Number }) }, { program_rows.Listing })),
--:   power = Function({}, { Optional(power_supply.PowerSupply) }),
--: }

return {}
