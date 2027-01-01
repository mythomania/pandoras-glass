-- Everything that the program can use of the computer and its operating system. linux.system and windows.system implement it, and
-- platform.lua passes it to the program, which gives each part only what that part needs. There is no other way to get any of it.
local pixel_images = require("draw.pixel_image")
local request_socket = require("linux.request_socket")
local applications = require("applications.application")
local tray = require("tray.tray")
local libarchive = require("files.libarchive")
local screen_capture = require("screens.screen_capture")
local card_drawer = require("model_3d.card_drawer")
local gpu_list = require("gpu.gpu_list")
local syntax_highlighter = require("writing.syntax_highlighter")
local dbus = require("dbus.polled_connection")
local disk = require("disks.disk")
local previous_versions = require("files.previous_versions")
local index_process = require("search.index_process")
local video = require("video.video_reader")
local folders = require("folders.folder")
local disk_folder = require("folders.disk_folder")
local font_reader = require("font.font_reader")
local fonts = require("text.fonts")
local glyphs = require("text.glyphs")
local indexed_source = require("search.indexed_source")
local installed_programs = require("commands.installed_programs")
local global_shortcuts = require("keys.global_shortcuts")
local languages = require("writing.languages")
local previews = require("image.preview_cache")
local memories = require("bind.memory")
local model_reader = require("model_3d.model_reader")
local file_system = require("files.file_system")
local app_folders = require("files.app_folders")
local other_windows = require("wayland.other_windows")
local open_pdf = require("pdf.open_pdf")
local image_encoder = require("image.image_encoder")
local image = require("image.image_reader")
local window_role = require("window.window_role")
local player = require("video.video_player")
local power_supply = require("power.power_supply")
local program_rows = require("processes.program_rows")
local networks = require("net.network")
local process_runner = require("commands.process_runner")
local save_queue = require("files.save_queue")
local server = require("web.server")
local services = require("dbus.service")
local sound_graph = require("audio_io.sound_graph")
local sound_output = require("audio_io.sound_output")
local video_source = require("video.media_source")
local sqlite = require("tables.sqlite")
local desktop_window_positions = require("window.desktop_window_positions")
local permanent_drives = require("files.permanent_drives")
local stores = require("object_store.store")
local streams = require("net.streams")
local system_clipboard = require("clipboard.system_clipboard")
local terminals = require("terminals.starting")
local trash = require("files.trash")
local windows = require("window.window")

--: local AppFolder = app_folders.AppFolderKind
-- list(): Returns the graphics cards.
-- select_gpu(gpu, on_unusable): Selects the card that draws the windows, as in linux.gpu_process. Initially none does. Calls
--   on_unusable(reason, was_in_use) if it can't be used. was_in_use: It has drawn something, or an environment variable names it.
-- is_gpu_rendering(): Returns whether a card is drawing the windows now.
--: GpuSelector = {
--:   list_gpus = Function({}, { List(gpu_list.Card) }),
--:   select_gpu = Function({ String, Function({ String, Boolean }, {}) }, {}),
--:   is_gpu_rendering = Function({}, { Boolean }),
--: }
-- permanent_drives: The disks that the user has marked as permanent; nil if unknown. get_max_size_bytes(): Returns how much space the
-- program's previews may use.
--: PreviewStoreOptions = { permanent_drives = Optional(permanent_drives.PermanentDrives), get_max_size_bytes = Function({}, { Number }) }
-- usable_processor_count: The processors that this program may use, at least 1. free_memory_bytes: The memory that programs can still use
-- without displacing others.
--: AvailableCapacity = { usable_processor_count = Number, free_memory_bytes = Optional(Number) }
-- Whether the system's "Open with" offers this program for some types of files. set_registered(is_registered): Returns whether that worked,
-- and the error.
--: FileAssociation = { is_registered = Function({}, { Boolean }), set_registered = Function({ Boolean }, { Boolean, Optional(String) }) }
-- A field is only optional if one of the systems doesn't support it: it's nil then, never a function that does nothing. Each implementation
-- has to name the fields that it sets to nil, which is_whole checks.
--
-- Time and events:
-- now_ms(): A monotonic clock. now_unix_seconds(): Seconds since 1970-01-01.
-- read_time_zone_file(): Returns the time zone of this computer as a file of the IANA database (TZif, RFC 9636), for times.time_zones; nil
--   if unknown.
-- schedule(callback, time_ms): Calls callback once when now_ms() has reached this time, while the program waits; nil cancels it. A function
--   has only one time: a new one replaces it.
-- wait(timeout_ms): Waits for up to timeout_ms (-1: no limit) while handlers of sound, connections and so on run, and returns whether any
--   did. For programs without a window; with one, its poll does this. A handler can't call it. An error in a handler is raised here on
--   Linux. On Windows it's logged, and the handler isn't called again.
--
-- Memory (computer.idle_garbage_collection, bind.memory):
-- random(byte_count): Returns random bytes.
--
-- Environment and processes of this program:
-- list_environment(): Returns all variables as "NAME=value", to pass them on to another program.
-- locale: The user's, such as "ja_JP.UTF-8", or on Windows "ja-JP".
-- cpu_architecture: "x86_64" or "aarch64".
-- find_app_folder_path(folder): Returns the path of a folder that only this program uses, which may not exist, or nil and the error.
--   "state": must be kept. "cache": can be created again. "data": what the user keeps in the program. "settings".
--   create_app_folder(folder): Also creates it. If the system's folder isn't writable, both return its substitute (files.app_folders).
-- app_folders: nil on systems without such substitutes.
-- acquire_single_instance(name, on_other_start): As in linux.single_instance. serve_requests(path, on_request): As `serve` in
--   linux.request_socket.
-- find_launch_token(): Returns the token from the program that started this one, which allows its window to come to the front
--   (xdg_activation_v1), or nil.
-- set_termination_deferred(is_deferred): While it's deferred, a request to end the program waits.
-- start_page_builder(output_path): Returns a stream to the process that writes the program of the web page to this file, or nil and the
--   error. The protocol is in lua/annotated_lua/page_companion.lua.
-- start_image_converter(jpeg_quality): Returns a stream to a new process that converts images (image.conversion_process), or nil and the
--   error. jpeg_quality: 1 to 100, for JPEGs that aren't made from another JPEG; nil: the encoder's default.
-- get_available_capacity(): Returns how much work the computer can do in addition.
--
-- Files and disks. get_folder(path) in the parameters returns the folders.folder.Folder at a path, as `at` of folders.disk_folder does.
-- replace_file(path, bytes), replace_file_without_sync(path, bytes): See files.file_system.
-- create_save_queue(on_write_failure_changed): Saves the program's own files without waiting for the disk (files.save_queue).
-- create_disk_folders(is_low_priority, on_entry_found): See folders.disk_folder. Gives access to all files, so it's only for the part of
--   the program that decides who may access what.
-- get_storage_properties(path, index_folder, permanent_drives): As search.indexed_source.GetStorageProperties.
-- find_free_disk_bytes(path): Returns how many bytes this user can still write there, or nil if unknown.
-- get_max_watched_folders(): Returns how many folders all programs of this user together can watch, or nil if unknown.
-- open_disks(get_folder): The disks of this computer, from UDisks (linux.local_disks). Connects to the system bus.
-- create_last_commit_source(get_folder): The content of files in the last commit of their Git repository.
-- open_object_store(path): Returns the manager of an object store, or nil and the error. Creates the file, but not its folder. Long operations run
--   in another process while the program waits (object_store.open_object_store).
-- open_index(path): Opens an index file for search.indexed_source. It's as private as the indexed content, so it has to be in a folder of
--   the user's cache that only the user can read. For content on an encrypted or removable disk, only create it if the user wants that
--   (search.indexes).
-- replace_database_file: object_store.replace_database_file; nil without SQLite.
-- open_database(path): Opens an SQLite database, which may be untrusted, in separate processes (linux.databases).
--
-- Images, video, documents and fonts:
-- open_image_source, read_image: `open` and `read` of image.image_reader, for images of every type. image_encoder: For the formats that need a
--   library.
-- open_preview_cache(options): The stored previews of files (image.preview_cache), or nil and the error.
-- open_video(source, callback): Opens a video or audio file (video.video_reader). The callback runs while the program waits.
-- play_video(film, options): Plays it (video.video_player) through sound_output_device.
-- pdf_support: Includes downloading the PDF library, which is needed once.
-- font_reader: For font files, not for the program's own fonts. fonts: Their `face` reads any file whose path it's given.
-- user_font_folder_path: Where fonts are installed for this user only; nil if that isn't possible. fontconfig reads it unless its
--   configuration was changed.
-- glyphs: For `replay` of draw.display_list.
-- read_3d_model(source, callback): Reads the model in a sandboxed process (model_3d.model_reader). The callback runs while the program
--   waits. Whoever receives the model has to close it.
-- set_3d_model_limits(max_memory_bytes, max_ms): Limits the memory and time for reading a model from now on.
-- model_gpu_process: A process with a graphics card that only draws 3D models.
-- languages: Those of the grammars that come with the program. create_syntax_highlighter(list_languages): Runs the grammars of the current
--   languages in separate processes.
--
-- Windows and the desktop:
-- open_window(options, role): Returns nil and the error if it failed. role: nil: an ordinary window. An event for one window ends the poll
--   of another.
-- find_window_role_error(role): Returns why no window can have this role, or nil.
-- get_desktop_window_service(): Returns nil if the desktop doesn't provide the positions of windows.
-- popup_mode_selector.select_popup_mode(mode): How controls beside a window are displayed. "popups". "part_of_window": As part of the
--   window, on desktops that provide the positions of windows. "by_desktop", the default: As "part_of_window" on desktops that draw popups
--   above all windows (popups_over_windows in wayland.window_positions), otherwise as popups.
-- set_windows_hidden(is_hidden, callback): Hides all windows of this program, or shows them where they were (linux.desktops).
--   Calls callback(has_succeeded, error).
-- list_desktop_windows(callback): Calls back with the windows of all programs, or with nil if the desktop doesn't provide them.
-- capture_all_screens(callback): Calls callback(images by screen name), or callback(nil, error).
-- create_screen_capturer(): Captures screens with wlr-screencopy. Its capabilities say what is possible here.
-- pick_color(callback): Lets the user pick a color anywhere on the screen. Calls callback(0xAARRGGBB), or callback(nil, error). The error
--   is nil if the user canceled.
-- system_clipboards: The clipboard for programs without the focus (linux.clipboards).
-- is_serving_clipboard(): Returns whether something that was copied in this program is still on the clipboard. Then the program has to keep
--   running without a window until another program copies something.
-- connect_global_shortcuts(): Shortcuts that work in all programs, through the desktop portal. Without a portal, subscribing to them is
--   interrupted.
-- subscribe_to_dark_mode(callback): Calls callback(is_dark) once that is known and whenever it changes. Never calls it if the desktop
--   doesn't provide it. Returns a function that unsubscribes.
-- subscribe_to_reduced_motion(callback): Calls callback(is_reduced) after each change. Until the first call, animations aren't reduced.
--   Returns a function that unsubscribes.
-- connect_accessibility_bus(): Returns a connection to the bus of screen readers, which the caller has to close, or nil if there is none.
-- open_url_with_default_app(url, callback): Calls callback(nil), or callback(error).
-- find_file_association(extensions): extensions: Such as "txt md". Returns nil if this isn't possible.
-- create_desktop_tray(): Whether the desktop displays the tray icons is unknown.
--
-- Sound:
-- sound_output_device: The user's sound server, which is only connected when something is played: PULSE_SERVER, or the default socket of
--   PulseAudio and PipeWire (audio_io.pulse_sound_output).
-- sound_graph: The user's PipeWire server (audio_io.pipewire_sound_graph), which is only connected on first use. The levels come through its
--   PulseAudio protocol (audio_io.pulse_peak_meters).
--
-- Network and D-Bus:
-- connect_dbus(bus): Returns a new connection. Whether the bus can be reached is only known later, from its state and the errors of the
--   calls.
-- network: All access to other computers. Without the library "tls", no secure connections are possible.
-- list_local_ip_addresses(): Returns the addresses at which other computers can reach this one.
-- web_server: Serves pages to other devices. It only listens once something is served.
--
-- Other programs:
-- create_application_list(get_folder): The programs of the desktop's menu (applications.on_linux). It can only start what the desktop
--   entries name, not other commands.
-- installed_programs: Those in the PATH with which this program was started.
-- create_command_runner(bubblewrap_path): Starts programs in a sandbox (bubblewrap), where they can only read the system's programs and
--   libraries and what they are given. nil: without a sandbox, with all permissions of the user.
-- create_terminal_process_starter(): Starts programs in pseudoterminals, with all permissions of the user.
-- create_process_listing(get_interval_ms): Lists all processes that this user can see (linux.process_listing). get_interval_ms(): Returns the
--   time between two updates.
-- find_power_supply(): Returns nil if the system doesn't provide it.
--: Computer = {
--:   now_ms = Function({}, { Number }),
--:   now_unix_seconds = Function({}, { Number }),
--:   read_time_zone_file = Function({}, { Optional(String) }),
--:   random_bytes = Function({ Number }, { String }),
--:   memory = memories.Memory,
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:   wait_for_events = Function({ Number }, { Boolean }),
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
--:   find_launch_token = Function({}, { Optional(String) }),
--:   set_termination_deferred = Optional(Function({ Boolean }, {})),
--:   start_page_builder = Function({ String }, { Optional(streams.Stream), Optional(String) }),
--:   start_image_converter = Optional(Function({ Optional(Number) }, { Optional(streams.Stream), Optional(String) })),
--:   get_available_capacity = Optional(Function({}, { AvailableCapacity })),
--:   files = file_system.FileSystem,
--:   replace_file = Function({ String, String }, { Optional(Boolean), Optional(String) }), replace_file_without_sync = Function({ String, String }, { Optional(Boolean), Optional(String) }),
--:   create_save_queue = Function({ Optional(Function({ String, Boolean }, {})) }, { save_queue.SaveQueue }),
--:   create_disk_folders = Function({ Optional(Boolean), Optional(Function({ String, file_system.FileStatus }, {})) }, { disk_folder.DiskFolders }),
--:   create_trash = Function({ Function({ String }, { folders.Folder }) }, { trash.Trash }),
--:   get_storage_properties = indexed_source.GetStorageProperties,
--:   find_free_disk_bytes = Function({ String }, { Optional(Number) }),
--:   get_max_watched_folders = Function({}, { Optional(Number) }),
--:   open_disks = Optional(Function({ Function({ String }, { folders.Folder }) }, { disk.Disks })),
--:   create_last_commit_source = Function({ Function({ String }, { folders.Folder }) }, { previous_versions.PreviousVersionSource }),
--:   open_object_store = Function({ String }, { Optional(stores.StoreManager), Optional(String) }),
--:   open_index = Function({ String }, { index_process.IndexFileClient }),
--:   replace_database_file = Optional(Function({ String, String, Function({ String }, {}) }, { Optional(Boolean), Optional(String) })),
--:   open_database = Optional(Function({ String }, { sqlite.DatabaseClient })),
--:   libarchive = Optional(libarchive.Libarchive),
--:   open_image_source = Function({ video_source.MediaSource, image.ImageOpenedCallback, Optional(image.ImageInfo) }, { image.Request }),
--:   read_image = Function({ video_source.MediaSource, image.ImageReadOptions, image.ImageReadCallback }, { image.Request }),
--:   image_encoder = Optional(image_encoder.ImageEncoder),
--:   open_preview_cache = Function({ PreviewStoreOptions }, { Optional(previews.PreviewCache), Optional(String) }),
--:   open_video = Function({ video_source.MediaSource, video.VideoOpenedCallback }, {}),
--:   play_video = Function({ video.OpenVideo, Optional(player.PlayerOptions) }, { player.Player }),
--:   pdf_support = open_pdf.Opening,
--:   font_reader = font_reader.FontReader,
--:   read_3d_model = Optional(Function({ video_source.MediaSource, model_reader.ModelReadCallback }, { model_reader.Request })),
--:   set_3d_model_limits = Optional(Function({ Number, Number }, {})),
--:   model_gpu_process = Optional(card_drawer.Card),
--:   syntax_languages = List(languages.Language),
--:   create_syntax_highlighter = Function({ Function({}, { List(languages.Language) }) }, { syntax_highlighter.SyntaxHighlighter }),
--:   fonts = fonts.Fonts,
--:   user_font_folder_path = Optional(String),
--:   glyphs = glyphs.GlyphImages,
--:   gpu_selector = Optional(GpuSelector),
--:   open_window = Function({ windows.WindowOptions, Optional(window_role.WindowRole) }, { Optional(windows.Window), Optional(String) }),
--:   find_window_role_error = Function({ window_role.WindowRole }, { Optional(String) }),
--:   get_desktop_window_service = Function({}, { Optional(desktop_window_positions.DesktopWindowService) }),
--:   popup_mode_selector = Optional({ select_popup_mode = Function({ String }, {}) }),
--:   set_windows_hidden = Optional(Function({ Boolean, Function({ Boolean, Optional(String) }, {}) }, {})),
--:   list_desktop_windows = Optional(Function({ Function({ Optional(List(other_windows.WindowIdentity)) }, {}) }, {})),
--:   capture_all_screens = Optional(Function({ Function({ Optional(Map(String, pixel_images.PixelImage)), Optional(String) }, {}) }, {})),
--:   create_screen_capturer = Optional(Function({}, { screen_capture.ScreenCapturer })),
--:   pick_color = Optional(Function({ Function({ Optional(Number), Optional(String) }, {}) }, {})),
--:   system_clipboards = Optional(system_clipboard.Clipboards),
--:   is_serving_clipboard = Optional(Function({}, { Boolean })),
--:   connect_global_shortcuts = Optional(Function({}, { global_shortcuts.GlobalShortcuts })),
--:   subscribe_to_dark_mode = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   subscribe_to_reduced_motion = Function({ Function({ Boolean }, {}) }, { Function({}, {}) }),
--:   connect_accessibility_bus = Function({}, { Optional(dbus.PolledConnection) }),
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
