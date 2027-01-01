-- Everything the library uses of the computer on Windows, made of win.dll and handed to each part that uses it. Whoever holds what this returns holds what that gives, and
-- nothing else here gives any.
--
--   system(opts) -> a Computer (computer.platform_interface); opts, as linux.system describes them: { c, hb, sqlite, tls, memory, root, app_id, name, log, getenv, collector }; c: c.win; root: as lua/path.lua has paths
-- What isn't there yet: recording sound; a bus of programs (bus is nil) and screen
-- readers. What would do it says docs/windows.md.
local abilities = require("computer.platform_interface")
local c_harfbuzz = require("c.harfbuzz")
local c_sqlite = require("c.sqlite")
local c_tls = require("c.tls")
local companions = require("windows.worker_process")
local desks = require("windows.window_events")
local dbus = require("input.dbus")
local files_of = require("windows.files")
local films = require("video.video_reader")
local folder = require("folders.folder")
local folders = require("folders.disk_folder")
local font_file = require("text.font_file")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local garbages = require("computer.idle_garbage_collection")
local glyphs = require("text.glyphs")
local harfbuzz = require("text.harfbuzz")
local indexes = require("search.indexes")
local inflate = require("inflate")
local keepers = require("object_store.open_store")
local locked = require("sandboxed_process.process")
local lockeds = require("windows.sandboxed_process")
local languages = require("writing.languages")
local memories = require("bind.memory")
local mixed_output = require("audio_io.mixed_sound_output")
local net_http = require("net.http")
local networks = require("windows.network")
local on_disk = require("files.file_system")
local outline = require("text.glyph_rasterizer")
local panes = require("windows.native_window")
local paint = require("text.color_glyphs")
local passing = require("files.temporary_files")
local saving = require("files.save_queue")
local passings = require("windows.data_exchange")
local path = require("path")
local pictures = require("image.image_reader")
local players = require("video.video_player")
local png = require("draw.png_decoder")
local servers = require("web.server")
local sound_lines = require("windows.sound_lines")
local standing = require("windows.standing")
local stands = require("window.desktop_window_positions")
local system_fonts = require("text.system_fonts")
local svg_image_renderer = require("svg.svg_image_renderer")
local flattened_reading = require("image.flattened_reading")
local texts = require("windows.buffer_strings")
local indexed = require("search.indexed_source")
local staying = require("files.permanent_drives")
local thumbnails = require("image.thumbnails")
local trash = require("windows.trash")
local tree_sitter_highlighter = require("writing.tree_sitter_highlighter")
local turns_of = require("windows.event_loop")
local grammar_unpacker = require("writing.grammar_unpacker")
local event_loops = require("event_loop")
local watching = require("windows.file_watcher")
local places = require("window.window_role")
local win = require("c.win")
local window = require("windows.window")
local windows = require("window.window")

-- Bytes of glyph images kept, as on Linux.
local GLYPH_BYTES = 32 * 1024 * 1024
-- ERROR_SHARING_VIOLATION
local IN_USE = 32

--: Which = OneOf("state", "cache", "data", "settings")
--: Options = { collector = garbages.LuaCollector, getenv = Function({ String }, { Optional(String) }), index_keeping = Optional(String), c = win.Library, hb = c_harfbuzz.Library, sqlite = Optional(c_sqlite.Library), tls = Optional(c_tls.Library), memory = memories.Memory, root = String, app_id = String, name = Optional(String), log = Function({ String }, {}) }
--: extends(on_disk.OpenFile, font_file.FontFile)
--: extends(inflate.Decoder, net_http.ContentDecoder)

-- A file of the IANA database with nothing but a rule, as time_zones.lua takes it (RFC 9636, section 3).
local function zone_file(rule)
	--: is(rule, String)
	--: returns(String)
	local standard = rule:match("^<[^>]*>([-%d:]+)") or "0"
	local sign, hours, minutes = standard:match("^(-?)(%d+):?(%d*)$")
	local west = ((tonumber(hours or "") or 0) * 60 + (tonumber(minutes or "") or 0)) * 60
	local east = (sign == "-" and west or -west) % 2 ^ 32
	-- One kind of time, no changes, and the 4 letters "STD\0"
	local head = "TZif2" .. ("\0"):rep(15) .. ("\0"):rep(16) .. "\0\0\0\1" .. "\0\0\0\4"
	local kind = string.char(math.floor(east / 2 ^ 24), math.floor(east / 2 ^ 16) % 256, math.floor(east / 2 ^ 8) % 256, east % 256) .. "\0\0" .. "STD\0"
	return head .. kind .. head .. kind .. "\n" .. rule .. "\n"
end

return function(opts)
	--: is(opts, Options)
	local c, memory, log = opts.c, opts.memory, opts.log
	local now_ms, unix_time = c.win_now_ms, c.win_unix_time
	local turns, files = turns_of(c, log), files_of(c, memory)
	local disk, random = files.on_disk, files.random
	local start = companions.new({ c = c, memory = memory, turns = turns, root = opts.root, now_ms = now_ms, log = log })
	local hb, unpacker = harfbuzz(opts.hb, memory), inflate(memory)
	local images, outlines = png(memory, unpacker), outline(memory)
	local images_of_glyphs = glyphs(outlines, paint(memory, outlines, images), GLYPH_BYTES, memory)

	-- https://learn.microsoft.com/en-us/windows/win32/shell/knownfolderid. Only settings go along to other computers.
	local function own_path(which)
		--: is(which, Which)
		--: returns(Optional(String), Optional(String))
		local base = files.about(which == "settings" and c.WIN_SHARED_DATA or c.WIN_LOCAL_DATA)
		if not opts.name or not base then return nil, "this app has no directories of its own" end
		local own = path.join(base, opts.name)
		return which == "settings" and own or path.join(own, which)
	end
	local function own_directory(which)
		--: is(which, Which)
		--: returns(Optional(String), Optional(String))
		local directory, trouble = own_path(which)
		if not directory then return nil, trouble end
		local ok, why = disk.create_private_directories(directory)
		return ok and directory or nil, why
	end
	local function zone()
		--: returns(Optional(String))
		local rule = files.about(c.WIN_ZONE)
		return rule and zone_file(rule) or nil
	end

	local function open_font(p)
		--: is(p, String)
		--: returns(Optional(font_file.FontFile), Optional(String))
		local font, err = disk.open_file_for_reading(p)
		if not font then return nil, err end
		return font
	end
	local settings = path.join(opts.root, "data/windows/fonts.conf")
	local function read_settings(p)
		--: is(p, String)
		--: returns(Optional(String), Optional(String))
		local own, why = disk.read_file(p)
		if not own or p ~= settings then return own, why end
		local places = "<fontconfig>"
		-- Those of all users, and those that this one installed
		local for_user = files.about(c.WIN_LOCAL_DATA)
		for _, one in ipairs({ files.about(c.WIN_FONTS) or "", for_user and for_user .. "/Microsoft/Windows/Fonts" or "" }) do
			if disk.find_file_type(one) == "dir" then places = places .. "<dir>" .. one:gsub("&", "&amp;"):gsub("<", "&lt;") .. "</dir>" end
		end
		return (own:gsub("<fontconfig>", (places:gsub("%%", "%%%%")), 1)), nil
	end
	local config, config_error = fontconfig.load_configuration({ cwd = nil, default_directory = path.dirname(settings), getenv = function() return nil end,
		files = { read_file = read_settings, find_file_type = disk.find_file_type, is_link = disk.is_link, list_directory = disk.list_directory, realpath = disk.realpath } })
	local fonts_of_system = nil
	if config then
		local kept_in = opts.name and own_directory("cache")
		local at = kept_in and path.join(kept_in, "fonts")
		fonts_of_system = system_fonts({ harfbuzz = hb, memory = memory, config = config,
			files = { list_directory = disk.list_directory, find_file_type = disk.find_file_type, stat = disk.stat, realpath = disk.realpath, open_file_for_reading = function(p) return (open_font(p)) end },
			cache = at and { read_cache = function() return (disk.read_file(at)) end, write_cache = function(text)
				local ok, err = disk.replace_file(at, text)
				if not ok then log("cannot keep the font cache: " .. tostring(err)) end
			end } })
	else log("no system fonts: " .. tostring(config_error)) end
	local locale = files.about(c.WIN_LANGUAGE) or "C"
	local all_fonts = fonts({ harfbuzz = hb, files = { open_file_for_reading = open_font }, locale = locale, system_fonts = fonts_of_system })

	local network, listen = networks({ c = c, memory = memory, turns = turns, now_ms = now_ms, now_unix_seconds = unix_time, certificates = function() return files.about(c.WIN_CERTIFICATES) end, random_bytes = random, decoder = unpacker.create_decoder, tls = opts.tls, log = log })
	local socket = { schedule = turns.wake, wait = turns.wait } --: is(socket, event_loops.WaitableEventLoop)
	local output = mixed_output({ playback_device = sound_lines({ c = c, memory = memory, turns = turns, now_ms = now_ms }), event_loop = { now_ms = now_ms, schedule = turns.wake }, memory = memory, log = log, channels = 2, max_delay_ms = 50 })
	local why_of = texts(c, memory).why
	-- What shut programs in and wasn't taken away, as this program ended before that. Those of another one that runs are left alone.
	local state, notes = opts.name and own_directory("state"), ""
	if state then
		local ok, why = disk.create_private_directories(path.join(state, "containers"))
		if ok then notes = path.join(state, "containers") else log("what shuts programs in can't be written down: " .. tostring(why)) end
		for _, one in ipairs(ok and disk.list_directory(notes) or {}) do
			local is_clear, code = c.win_clear_shut(path.join(notes, one.name))
			if not is_clear and math.abs(code or 0) ~= IN_USE then log("the container " .. one.name .. " is still there: " .. why_of(code)) end
		end
	end
	local start_locked = locked({ start_process = lockeds({ c = c, memory = memory, turns = turns, root = opts.root, random_bytes = random, notes = notes, now_ms = now_ms, log = log }), schedule = turns.wake, now_ms = now_ms, log = log })
	local picture = pictures.create_image_reader({ files = disk, memory = memory, root = opts.root, event_loop = socket, start_process = start_locked, now_ms = now_ms, vector_image_renderer = svg_image_renderer.create_svg_image_renderer({ fonts = { family_face = all_fonts.load_family_face, preferred_face = all_fonts.load_preferred_face, list = function(faces, more) return all_fonts.create_font_list(faces, more) end }, schedule = turns.wake, now_ms = now_ms }), embedded_image_extractor = flattened_reading.create_flattened_image_reader({ now_ms = now_ms, schedule = turns.wake, now_unix_seconds = unix_time, memory = memory }) })
	local sqlite = opts.sqlite
	local open_store = sqlite and keepers({ start_worker_process = start, memory = memory, library = sqlite, schedule = turns.wake, files = disk, random_bytes = random, now_unix_seconds = unix_time, now_ms = now_ms, log = log })
		or function() return nil, "this app was started without SQLite" end
	local index = indexes({ maintenance_script_path = opts.index_keeping, start_worker_process = start, schedule = turns.wake, now_ms = now_ms, log = log })

	local passing_of, desk = passings(c, memory, log), desks(c, memory, turns, log)
	local all = {}
	--: is(all, Map(windows.Window, Function({}, {})))
	local shown = { c = c, memory = memory, turns = turns, desk = desk, passing = passing_of, glyphs = images_of_glyphs, windows = all, now_ms = now_ms, log = log }
	--: is(shown, panes.System)
	local function open_window(o, where)
		--: is(o, windows.WindowOptions)
		--: is(where, Optional(places.WindowRole))
		--: returns(Optional(windows.Window), Optional(String))
		desk.own(0, function(event)
			passing_of.heard(event)
			if event.kind == c.WIN_PLACES then
				for _, screens_changed in pairs(all) do screens_changed() end
			end
		end)
		return window.open(shown, o, where)
	end
	local unpack_languages = grammar_unpacker.create_grammar_unpacker({ start = start, files = disk, log = log, get_destination_folder = function()
		local own, why = own_directory("cache")
		local folder = own and path.join(own, "languages")
		if not folder then return nil, why end
		local ok, trouble = disk.create_private_directories(folder)
		if not ok then return nil, trouble end
		-- Processes that are shut in load them.
		local is_let, code = c.win_let_ours_read(folder)
		return is_let and folder or nil, why_of(code)
	end })
	local function standing_of()
		--: returns(Optional(stands.DesktopWindowService))
		return standing({ c = c, memory = memory, desk = desk, windows = all })
	end
	local function problem_with_window(where)
		--: is(where, places.WindowRole)
		--: returns(Optional(String))
		return window.problem_with(shown, where)
	end

	-- On the same disk it's as well protected as what it's of, and gone with it. TODO: what another disk is: BitLocker, a stick, a server
	local function place_of(from, directory, _)
		--: is(from, String); is(directory, String); is(_, Optional(staying.PermanentDrives))
		local real, own = disk.realpath(from), disk.realpath(directory)
		local one, other = real and disk.status(real), own and disk.status(own)
		local place = { is_encrypted = nil, is_removable = nil, needs_password = nil, disk_id = nil } --: is(place, indexed.StorageProperties)
		if not one or not other or one.device_id ~= other.device_id then return place end
		place.is_removable, place.needs_password = false, false
		local is_encrypted = disk.is_encrypted_individually(from)
		if is_encrypted ~= nil then place.is_encrypted = is_encrypted and not disk.is_encrypted_individually(directory) end
		return place
	end
	--: is(place_of, indexed.GetStorageProperties)

	local garbage = garbages.create_idle_garbage_collection(opts.collector, now_ms)

	local computer = {
		getenv = opts.getenv,
		create_idle_garbage_collector = garbage.create_idle_garbage_collector,
		collect_garbage_for_ms = garbage.collect_garbage_for_ms,
		set_frequent_garbage_collection = garbage.set_frequent_garbage_collection,
		now_ms = now_ms,
		now_unix_seconds = unix_time,
		memory = memory,
		fonts = all_fonts,
		glyphs = images_of_glyphs,
		locale = locale,
		open_window = open_window,
		find_window_role_error = problem_with_window,
		get_desktop_window_service = standing_of,
		replace_file = disk.replace_file,
		replace_file_without_sync = disk.replace_file_without_sync,
		open_object_store = open_store,
		open_index = index.open,
		get_storage_properties = place_of,
		sound_output_device = output,
		open_video = films({ files = disk, memory = memory, root = opts.root, event_loop = socket, start_process = start_locked, now_ms = now_ms }),
		syntax_languages = languages.list_built_in_languages(opts.root .. "/data/languages", opts.root .. "/native/windows-x86_64/languages", ".dll.gz"),
		create_last_commit_source = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			return require("repositories.git_commit")({ start = start_locked, files = disk, memory = memory, root = opts.root, get_folder = at, schedule = turns.wake, now_ms = now_ms, log = log })
		end,
		create_syntax_highlighter = function(list)
			--: is(list, Function({}, { List(languages.Language) }))
			return tree_sitter_highlighter.create_tree_sitter_highlighter({ files = disk, memory = memory, root = opts.root, start = start_locked, schedule = turns.wake, now_ms = now_ms, list_languages = list, log = log, unpack_grammars = unpack_languages })
		end,
		pdf_support = require("pdf.open_pdf")({ start = start_locked, files = disk, memory = memory, root = opts.root, schedule = turns.wake, now_ms = now_ms, platform = "windows-x86_64", folder = (own_path("data")) and (own_path("data") or "") .. "/libraries" }),
		font_reader = require("font.font_reader").create_font_reader({ start_sandboxed_process = start_locked, files = disk, memory = memory, program_folder_path = opts.root, schedule = turns.wake, now_ms = now_ms }),
		open_image_source = picture.open_image,
		read_image = picture.read_image,
		play_video = players({ memory = memory, sound_output = output, schedule = turns.wake, now_ms = now_ms }),
		wait_for_events = turns.wait,
		start_image_converter = nil,
		get_available_capacity = nil,
		start_page_builder = function(to)
			--: is(to, String)
			return start("start=annotated_lua.page_companion", { to })
		end,
		create_save_queue = function(told)
			--: is(told, Optional(Function({ String, Boolean }, {})))
			return saving({ start = start, files = disk, memory = memory, wait = turns.wait, log = log, on_write_failure_changed = told })
		end,
		schedule = turns.wake,
		-- Nothing can listen there so far.
		list_local_ip_addresses = function() return {} end,
		web_server = servers.new({ listen = listen, schedule = turns.wake, memory = memory, now_ms = now_ms, now_unix_seconds = unix_time, random_bytes = random, log = log }),
		network = network,
		files = disk,
		create_app_folder = own_directory,
		find_app_folder_path = own_path,
		-- TODO: Windows has no file system in memory that is always there, so nothing stands in for a folder that can't be written to.
		app_folders = nil,
		replace_database_file = nil,
		home_folder_path = files.about(c.WIN_HOME) or "/C:/",
		create_trash = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			return trash({ at = at, c = c, memory = memory, turns = turns, files = disk })
		end,
		-- TODO: SPI_GETCLIENTAREAANIMATION
		subscribe_to_reduced_motion = function() return function() end end,
		subscribe_to_dark_mode = function(told)
			--: is(told, Function({ Boolean }, {}))
			local known = nil --: is(known, Optional(Number))
			return turns.watch(function() return c.win_is_dark() ~= known end, function()
				known = c.win_is_dark()
				told(known == 1)
			end)
		end,
		read_time_zone_file = zone,
		open_preview_cache = function(o)
			--: is(o, abilities.PreviewStoreOptions)
			local own, why = own_directory("cache")
			if not own then return nil, why end
			return thumbnails.create_thumbnail_cache({ files = disk, get_storage_properties = place_of, permanent_drives = o.permanent_drives, memory = memory, event_loop = { now_ms = now_ms, schedule = turns.wake }, now_unix_seconds = unix_time, root = own .. "/thumbnails", private_folder_path = own .. "/small looks",
				name = opts.app_id, get_max_byte_count = o.get_max_size_bytes, log = log })
		end,
		-- TODO: GetSystemPowerStatus, GetDiskFreeSpaceExW
		find_power_supply = function() return nil end,
		find_free_disk_bytes = function() return nil end,
		get_max_watched_folders = function() return nil end,
		create_disk_folders = function(is_low)
			--: is(is_low, Optional(Boolean))
			return folders({ is_low_priority = is_low, start_worker_process = start, schedule = turns.wake, now_ms = now_ms, watch_folder = watching({ c = c, memory = memory, turns = turns }) })
		end,
		random_bytes = random,
		find_file_association = function(endings)
			--: is(endings, String)
			local program = opts.root .. "/bin/pdog.exe"
			if not opts.name or disk.find_file_type(program) ~= "file" then return nil end
			return { is_registered = function() return c.win_is_open_with(program) ~= 0 end, set_registered = function(is_on)
				--: is(is_on, Boolean)
				local ok, code = c.win_open_with(program, "Pandora's Glass", endings, is_on and 1 or 0)
				return ok ~= nil, not ok and why_of(code) or nil
			end }
		end,
		-- TODO: function() return require("windows.notification_icon")(c, memory, turns, now_ms) end, once native/windows-x86_64/win.dll is built from the source with tray.c. With one that lacks win_tray_next the program ends at its first wait.
		create_desktop_tray = nil,
		-- Whoever was started just now lets the one that runs come to the front (win_only_one): windows.window's TOKEN
		find_launch_token = function() return "windows" end,
		acquire_single_instance = function(name, asked)
			--: is(name, String); is(asked, Function({}, {}))
			local is_first, code = c.win_only_one(name)
			if not is_first then return nil, "cannot see whether it runs already: " .. why_of(code) end
			if is_first == 0 then return nil, "it runs already" end
			local is_called = false
			return turns.watch(function()
				is_called = c.win_was_called() ~= 0 or is_called
				return is_called
			end, function()
				is_called = false
				asked()
			end)
		end,
		connect_accessibility_bus = function() return nil end,
		-- Not built for Windows. docs/windows.md says what would do it.
		serve_requests = nil, create_application_list = nil, create_screen_capturer = nil, create_command_runner = nil, open_disks = nil, user_font_folder_path = nil, gpu_selector = nil, set_termination_deferred = nil, installed_programs = nil, cpu_architecture = nil, connect_global_shortcuts = nil, libarchive = nil, set_3d_model_limits = nil, list_environment = nil,
		model_gpu_process = nil, open_url_with_default_app = nil, open_database = nil, pick_color = nil, create_process_listing = nil, read_3d_model = nil, set_windows_hidden = nil, sound_graph = nil, capture_all_screens = nil, create_terminal_process_starter = nil, list_desktop_windows = nil, image_encoder = nil,
		-- Windows has one clipboard for all, which its windows follow (windows.data_exchange), and keeps what was copied when a program ends.
		system_clipboards = nil, is_serving_clipboard = nil,
		-- Only Linux has buses of D-Bus, and desktops that draw popups above all windows.
		connect_dbus = nil, popup_mode_selector = nil,
	} --: is_whole(computer, abilities.Computer)
	return computer
end
