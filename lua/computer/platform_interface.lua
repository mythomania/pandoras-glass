-- What a program can use of the computer that it runs on, whichever system that has: the whole of it. linux.system and windows.system each make one, and platform.lua hands it to the
-- program, which hands each part only what that part needs. Whoever holds a Computer holds what is in it, and nothing else gives any of it.
--
-- That a system really has all of this is proven where its table is made (is_whole there: an ability that it hasn't has to be named, as nil). An ability is Optional here if a system
-- hasn't got it: then the program goes without, and there is never one that does nothing instead.
--
--   Computer:
--     graphics: list() -> the graphics cards (gpu.gpu_list); choose(which, told): which of them draws windows, as in linux.gpu_process. At first, none does. told(why, was_counted_on): it can't be used. was_counted_on: it has drawn something, or the environment names it;
--       draws(): whether one does now
--     popups: choose(way): how what is beside a window is shown: "by_desktop": as popups, or as parts of the window on a desktop that draws popups above all windows (wayland.window_positions's
--       popups_over_windows); "popups"; "part_of_window": that wherever the desktop says where windows are. At first "by_desktop"
--     now_ms(): a monotonic clock, milliseconds. unix_time(): seconds since 1970
--     getenv(name) -> an environment variable, or nil. list_environment() -> all of them, as "NAME=value", for handing on to a program that is started
--     memory: bind.memory
--     fonts: text.fonts; fonts.face reads any file it is given the path of
--     glyphs: text.glyphs, for draw.list's replay
--     locale: the person's, such as "ja_JP.UTF-8", or on Windows "ja-JP"
--     stands() -> window.desktop_window_positions' Stands, or nil where the desktop doesn't tell where windows are
--     set_windows_hidden(is_hidden, done): hides all windows of this program, or shows them where they were (linux.desktops' set_hidden). done(whether it worked, why not)
--     problem_with_window(where) -> why no window can be there, by window.window_role, or nil
--     open_window(opts, where) -> window.window, or nil and why; where: as window.window takes it, nil: an ordinary one; opts: { title,
--       width, height, min_width, min_height } (logical pixels), and touch, bare and floats, as
--       window.window takes it. What
--       arrives for one window ends the wait of another's poll
--     replace_file(path, bytes, may_be_lost) -> true, or nil and why: all of it or nothing (files.file_system). It waits for the disk
--     saving(told) -> a files.save_queue, which saves the program's own files without waiting for the disk. told: as it has it, or nil
--     clipboards: linux.clipboards': open(can_start_x11) -> clipboard.system_clipboard's SystemClipboard, or nil if this desktop has none for programs without focus. can_start_x11: XWayland may be started for it
--     open_store(path) -> a keeper of object_store.store, or nil and why; makes the file, not its directory. What takes long goes on in
--       another process, and while the program waits for something (object_store.open_store)
--     open_index(path) -> a search.index_process Filed, for search.indexed_source. What is in such a file is as private as what it's about, so its directory has
--       to be the user's alone, and belongs into their cache. That one for something on an encrypted or removable disk is wanted, search.indexed_source wants to be told (search.indexes)
--     libarchive: files.libarchive's, with the library of this system (linux.libarchive_process)
--     open_database(path) -> a tables.sqlite Asking for an SQLite database that can come from anybody, in processes of its own (linux.databases)
--     place_of(path, directory, staying) -> a search.indexed_source Place: what `path` is on, for what is known of it and kept in `directory` (search.indexed_source's PlaceOf)
--     sound: audio_io.pulse_sound_output on the user's sound server, which is only looked for when something
--       is played: PULSE_SERVER, or the usual place of PulseAudio and PipeWire
--     open_picture(from, done), read_picture(from, options, done): image.image's open and read, for pictures of every kind. write_pictures: a image.image_encoder, for the formats
--       that need a library of their own
--     model_card: where 3D models are drawn, for model_3d.card_drawer: a process with a graphics card that is only for them
--     limit_models(most_memory, most_ms): the memory (bytes) and the time that reading a 3D model may take from now on
--     read_model(from, done) -> { cancel }: the 3D model of a file, read in a locked process (model_3d.model_reader's read). from: { path } or
--       { bytes }. done(model, why) is called while the program waits for something. Whoever gets a model closes it
--     pdf: PDF files, and the library for them, which has to be downloaded once (pdf.open_pdf)
--     read_fonts: a font.font_reader Reader, for font files, not for the fonts of the program
--     font_folder: where fonts are installed for this user alone; nil: they can't be here. (fontconfig reads it, unless its configuration was changed.)
--     open_film(from, done): video.video's open, for films, and files with sound alone. from: { path } or
--       { bytes }. done(film, why) is called while the program waits for something
--     play_film(film, options): video.player's play, with the sound above
--     languages: those of texts that come with it (writing.languages). colorer(list) -> a writing.syntax_highlighter for these texts, whose grammars run in processes of their own. list(): the languages by now
--     last_commit(at) -> a files.previous_versions Earlier: what files had in the last commit of their Git repository. at: as disk_folders has it
--     wait(timeout_ms) -> whether something happened: for a program without a window. Until then, or up to
--       timeout_ms (-1: without an end), nothing runs; then what sound, connections and so on have to do.
--       With a window, its poll does this. An error in a handler, such as that of a connection
--     wake(f, time): f is called once when now_ms has reached time, while the program waits for something; nil: it isn't.
--       A function has one time: a new one replaces it
--     addresses(): linux.local_ip_addresses': those of this machine by which others can reach it
--     web: web.server, which hands things to pages on other devices; it listens only once something is handed out
--     bus(which) -> a new connection to a bus of D-Bus, "session" or "system": a Bus of dbus.service, which hands out single programs.
--       Whether it can be reached shows later: its state, and the problem of each call.
--     network: linux.network, everything outside of this machine and its programs; without the library "tls" nothing secure
--     files: files.file_system's Files
--     build_page(to) -> a stream to the process that writes the program of the app's web page to that file, or nil and why. It answers as lua/annotated_lua/page_companion.lua says
--     start_converter(quality) -> a stream to a new process that converts pictures (image.conversion_process), or nil and why. quality: of a JPEG that isn't made from one (1 to 100); nil: the encoder's own. nil: this system has no such processes yet
--     room_for_work() -> how much this computer can do beside: the processors that this program may use, at least 1, and the memory that programs can still take without others being pushed out; nil where the system isn't asked yet
--     own_directory(which) -> the path of a directory that only this program uses, which is there then, or nil and why. which: "state", for what has to
--       last, "cache", for what can be made again, "data", for what people keep with it, or "settings". own_path(which): the same, and it needn't be there
--       Where the system's folder can't be written to, both give the one that stands in for it (files.app_folders). own_places: linux.app_folders', or nil where nothing stands in
--     move_database(from, to, coming): object_store.replace_database_file's, or nil without SQLite
--     home: the path of the person's own directory
--     trash(at) -> files.trash' Trash. at: as disk_folders has it
--     hear_shade(told) -> stop. told(is_dark): whether the desktop is dark, once that is known and whenever it changes; nothing is told where nobody knows
--     applications(folder_at) -> application.Applications: the programs of the desktop's menu, each of which can be started (applications.on_linux). folder_at: on_disk's at.
--       No command can be given: only what the menu's files name
--     installed: commands.installed_programs's Installed, by the PATH that this program was started with. runs_on: the processor that this program is running for, "x86_64" or "aarch64"; nil where nobody needs it
--     terminal_programs() -> terminals.starting's start: runs programs in pseudoterminals, as the user, with all that the user may do
--     commands(wall) -> commands.process_runner's Commands, which starts the programs it's asked to open. wall: the path of bubblewrap, in which each then runs: it reads the system's programs and
--       libraries and what it is handed, and nothing else; nil: they run as the user, with all that the user may do
--     keys() -> keys.global_shortcuts' Keys: keys that the desktop lets this program have from anywhere, by its portal. Where there is none, following them is interrupted
--     is_lending() -> whether a connection without a window is still needed, as what was copied in the window is on the clipboard: until another program copies something, the program has to go on
--     capturing() -> screens.capturing's Capturing: pictures of the screens, by wlr-screencopy. What it can do here, its describe says
--     hear_stillness(told) -> stop. told(is_still): whether the desktop is set to show fewer animations, after each change; false before the first call
--     zone() -> the time zone of this computer, as a file of the IANA database has it (RFC 9636), for times.time_zones and schedules.local_times; nil if nobody knows
--     small_looks({ staying, most_bytes }) -> image.previews' Looks: small pictures of what is on the disk, kept there, or nil and why. staying: files.permanent_drives's Staying: which disks stay, as the person says, or nil: nobody said. most_bytes(): so much of what this program made stays
--     power() -> power.power_supply's PowerSupply. room(path) -> how many bytes this user can still write there, or nil. most_followed() -> how many folders all programs of this user together can follow, or nil. Each nil where the system doesn't say it
--     drives(folder_at) -> the disks.disk.Disks of this computer, from UDisks on the system's bus (linux.drives); folder_at(path): the Folder there. The bus is connected at the call
--     process_rows(interval_ms) -> a processes.program_rows.Listing of all processes that this user can see (linux.running_rows); interval_ms(): between two times of looking
--     windows(told): told(the windows of all programs: title, process number and application id, as wayland.other_windows has them), or told(nil) where the desktop doesn't say them
--     sound_graph: a audio_io.sound_graph.SoundGraph of the user's PipeWire server (audio_io.pipewire_graph), which is only looked for when it's first used; its levels come through the
--       server's PulseAudio protocol (audio_io.pulse_levels), at the place of `sound`
--     disk_folders(is_low, met) -> { at(path) -> a folder.Folder, close() }: folders.disk_folder, with changes that others make. For the part of a program that decides who may reach what.
--       met: folders.disk_folder's
--     only_one(name, asked): linux.single_instance, for a program that runs once
--     answering(path, came): linux.request_socket's serve, at which others wait for an answer
--     random(n) -> n random bytes
--     launch_token() -> what the program that started this one gave it, so that its window may come to the front (xdg_activation_v1); nil if nothing
--     accessibility_bus() -> a connection (input.dbus) to the bus of screen
--       readers, for the caller to close; nil if there is none
--     before_waiting(has_closed), collect_for(ms), collect_often(is_so): for giving back memory (computer.idle_garbage_collection). before_waiting: nil if there is little to give back, or a function that goes on
--       with it for so many ms -> whether that was all; has_closed: a window was closed. collect_for: collects garbage for up to so long -> whether everything was looked at. collect_often: for whoever is about to make a lot of it
--     hold_ending(is_held): while it's held, a request to end the program waits
--     open_address(address, told): has the desktop open a web address or the like with the program for it. told(nil), or told(why not)
--     open_with(endings) -> what offers this program in the system's "Open with" for files with these endings, such as "txt md", or nil: is_on(), set(is_on) -> whether that worked, and why not
--     desktop_tray() -> tray.tray's DesktopTray. Whether the desktop shows it isn't known
--     take_screens(told): told(a picture of each screen by its name), or told(nil, why). pick_color(told): the person picks a color anywhere on the screen: told(0xAARRGGBB), or told(nil, why); why is nil if they gave up
local request_socket = require("linux.request_socket")
local applications = require("applications.application")
local tray = require("tray.tray")
local libarchive = require("files.libarchive")
local capturing = require("screens.capturing")
local card_drawer = require("model_3d.card_drawer")
local gpu_list = require("gpu.gpu_list")
local syntax_highlighter = require("writing.syntax_highlighter")
local dbus = require("input.dbus")
local disk = require("disks.disk")
local previous_versions = require("files.previous_versions")
local index_process = require("search.index_process")
local video = require("video.video")
local folders = require("folders.folder")
local disk_folder = require("folders.disk_folder")
local font_reader = require("font.font_reader")
local fonts = require("text.fonts")
local glyphs = require("text.glyphs")
local indexed_source = require("search.indexed_source")
local installed_programs = require("commands.installed_programs")
local global_shortcuts = require("keys.global_shortcuts")
local languages = require("writing.languages")
local previews = require("image.previews")
local memories = require("bind.memory")
local model_reader = require("model_3d.model_reader")
local file_system = require("files.file_system")
local app_folders = require("files.app_folders")
local other_windows = require("wayland.other_windows")
local open_pdf = require("pdf.open_pdf")
local image_encoder = require("image.image_encoder")
local image = require("image.image")
local window_role = require("window.window_role")
local player = require("video.player")
local power_supply = require("power.power_supply")
local program_rows = require("processes.program_rows")
local raster = require("draw.raster")
local networks = require("net.network")
local process_runner = require("commands.process_runner")
local save_queue = require("files.save_queue")
local server = require("web.server")
local services = require("dbus.service")
local sound_graph = require("audio_io.sound_graph")
local sound_output = require("audio_io.sound_output")
local video_source = require("video.video_source")
local sqlite = require("tables.sqlite")
local desktop_window_positions = require("window.desktop_window_positions")
local permanent_drives = require("files.permanent_drives")
local stores = require("object_store.store")
local streams = require("net.streams")
local system_clipboard = require("clipboard.system_clipboard")
local terminals = require("terminals.starting")
local trash = require("files.trash")
local windows = require("window.window")

--: local AppFolder = app_folders.OwnFolder
--: GpuSelector = {
--:   list = Function({}, { List(gpu_list.Card) }),
--:   select_gpu = Function({ String, Function({ String, Boolean }, {}) }, {}),
--:   is_gpu_rendering = Function({}, { Boolean }),
--: }
--: PreviewStoreOptions = { permanent_drives = Optional(permanent_drives.PermanentDrives), get_max_size_bytes = Function({}, { Number }) }
--: AvailableCapacity = { usable_processors = Number, free_memory_bytes = Optional(Number) }
--: FileAssociation = { is_registered = Function({}, { Boolean }), set_registered = Function({ Boolean }, { Boolean, Optional(String) }) }
--: Computer = {
--:   now_ms = Function({}, { Number }),
--:   unix_time = Function({}, { Number }),
--:   read_time_zone_file = Function({}, { Optional(String) }),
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
--:   find_app_folder_path = Function({ AppFolder }, { Optional(String), Optional(String) }),
--:   app_folders = Optional(app_folders.AppFolders),
--:   create_app_folder = Function({ AppFolder }, { Optional(String), Optional(String) }),
--:   acquire_single_instance = Function({ String, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:   serve_requests = Optional(Function({ String, Function({ String, request_socket.RequestConnection }, {}) }, { Optional(Function({}, {})), Optional(String) })),
--:   launch_token = Function({}, { Optional(String) }),
--:   set_termination_deferred = Optional(Function({ Boolean }, {})),
--:   start_page_builder = Function({ String }, { Optional(streams.Stream), Optional(String) }),
--:   start_image_converter = Optional(Function({ Optional(Number) }, { Optional(streams.Stream), Optional(String) })),
--:   get_available_capacity = Optional(Function({}, { AvailableCapacity })),
--:   files = file_system.Files,
--:   replace_file = Function({ String, String, Optional(Boolean) }, { Optional(Boolean), Optional(String) }),
--:   create_save_queue = Function({ Optional(Function({ String, Boolean }, {})) }, { save_queue.Saving }),
--:   create_disk_folders = Function({ Optional(Boolean), Optional(Function({ String, file_system.Status }, {})) }, { disk_folder.DiskFolders }),
--:   create_trash = Function({ Function({ String }, { folders.Folder }) }, { trash.Trash }),
--:   get_storage_properties = indexed_source.GetStorageProperties,
--:   find_free_disk_bytes = Function({ String }, { Optional(Number) }),
--:   get_max_watched_folders = Function({}, { Optional(Number) }),
--:   open_disks = Optional(Function({ Function({ String }, { folders.Folder }) }, { disk.Disks })),
--:   create_last_commit_source = Function({ Function({ String }, { folders.Folder }) }, { previous_versions.PreviousVersionSource }),
--:   open_store = Function({ String }, { Optional(stores.StoreManager), Optional(String) }),
--:   open_index = Function({ String }, { index_process.IndexFileClient }),
--:   replace_database_file = Optional(Function({ String, String, Function({ String }, {}) }, { Optional(Boolean), Optional(String) })),
--:   open_database = Optional(Function({ String }, { sqlite.DatabaseClient })),
--:   libarchive = Optional(libarchive.Libarchive),
--:   open_image_source = Function({ video_source.MediaSource, image.ImageOpenedCallback, Optional(image.ImageInfo) }, { image.Request }),
--:   read_image = Function({ video_source.MediaSource, image.ImageReadOptions, image.ImageReadCallback }, { image.Request }),
--:   image_encoder = Optional(image_encoder.Writing),
--:   open_preview_cache = Function({ PreviewStoreOptions }, { Optional(previews.PreviewCache), Optional(String) }),
--:   open_video = Function({ video.VideoSource, video.VideoOpenedCallback }, {}),
--:   play_video = Function({ video.Film, Optional(player.PlayerOptions) }, { player.Player }),
--:   pdf_support = open_pdf.Opening,
--:   font_reader = font_reader.FontReader,
--:   read_3d_model = Optional(Function({ video_source.MediaSource, model_reader.ModelReadCallback }, { model_reader.Request })),
--:   set_3d_model_limits = Optional(Function({ Number, Number }, {})),
--:   model_gpu_process = Optional(card_drawer.Card),
--:   languages = List(languages.Language),
--:   create_syntax_highlighter = Function({ Function({}, { List(languages.Language) }) }, { syntax_highlighter.Colorer }),
--:   fonts = fonts.Fonts,
--:   user_font_folder_path = Optional(String),
--:   glyphs = glyphs.M,
--:   gpu_selector = Optional(GpuSelector),
--:   open_window = Function({ windows.WindowOptions, Optional(window_role.WindowRole) }, { Optional(windows.Window), Optional(String) }),
--:   find_window_role_error = Function({ window_role.WindowRole }, { Optional(String) }),
--:   get_desktop_window_service = Function({}, { Optional(desktop_window_positions.DesktopWindowService) }),
--:   popup_mode_selector = Optional({ select_popup_mode = Function({ String }, {}) }),
--:   set_windows_hidden = Optional(Function({ Boolean, Function({ Boolean, Optional(String) }, {}) }, {})),
--:   list_desktop_windows = Optional(Function({ Function({ Optional(List(other_windows.Window)) }, {}) }, {})),
--:   capture_all_screens = Optional(Function({ Function({ Optional(Map(String, raster.Image)), Optional(String) }, {}) }, {})),
--:   create_screen_capturer = Optional(Function({}, { capturing.ScreenCapturer })),
--:   pick_color = Optional(Function({ Function({ Optional(Number), Optional(String) }, {}) }, {})),
--:   system_clipboards = Optional(system_clipboard.Clipboards),
--:   is_serving_clipboard = Optional(Function({}, { Boolean })),
--:   connect_global_shortcuts = Optional(Function({}, { global_shortcuts.Keys })),
--:   subscribe_to_dark_mode = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   subscribe_to_reduced_motion = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   connect_accessibility_bus = Function({}, { Optional(dbus.Conn) }),
--:   sound_output_device = sound_output.SoundOutput,
--:   sound_graph = Optional(sound_graph.SoundGraph),
--:   connect_dbus = Optional(Function({ OneOf("session", "system") }, { services.Bus })),
--:   network = networks.Network,
--:   list_local_ip_addresses = Function({}, { List(String) }),
--:   web_server = server.WebServer,
--:   open_url_with_default_app = Optional(Function({ String, Function({ Optional(String) }, {}) }, {})),
--:   create_application_list = Optional(Function({ Function({ String }, { folders.Folder }) }, { applications.Applications })),
--:   find_file_association = Optional(Function({ String }, { Optional(FileAssociation) })),
--:   create_desktop_tray = Optional(Function({}, { tray.DesktopTray })),
--:   installed_programs = Optional(installed_programs.InstalledPrograms),
--:   cpu_architecture = Optional(String),
--:   create_command_runner = Optional(Function({ Optional(String) }, { process_runner.ProgramOpener })),
--:   create_terminal_process_starter = Optional(Function({}, { terminals.StartTerminalProcess })),
--:   create_process_listing = Optional(Function({ Function({}, { Number }) }, { program_rows.Listing })),
--:   find_power_supply = Function({}, { Optional(power_supply.PowerSupply) }),
--: }

return {}
