-- Everything the library uses of the system, for Linux, made of the C
-- libraries and handed to each part that uses it. Whoever holds what this
-- returns holds what that gives, and nothing else here gives any.
--
--   system(opts) -> a Computer (computer.platform_interface, which says what each part of it does); opts:
--     c, hb: the C library and HarfBuzz (c.libc, c.harfbuzz)
--     memory: bind.memory; share: bind.core's
--     sqlite: c.sqlite, or nil for a program that opens no store
--     architecture: "x86_64" or "aarch64"
--     getenv(name) -> an environment variable, or nil; collector: LuaJIT's garbage collector, as computer.idle_garbage_collection has it
--     index_keeping: search.indexes' keeping, or nil
--     root: the directory that holds native/ and data/
--     app_id: the program's id, for the compositor, input methods and the sound server. mixer_name: what people see it as beside its sound; nil: the id

--     name: what this program's own directories are called, or nil for none. What is known of the system's fonts is kept there; without, each start
--       reads them all when it first needs them
--     DRAWS_ON in the environment: which graphics card draws windows, as choose() of linux.gpu_process has it. It overrides graphics.choose()
--     log(message): told of what goes wrong without stopping anything
local abilities = require("computer.platform_interface")
local local_ip_addresses = require("linux.local_ip_addresses")
local resource_availability = require("linux.resource_availability")
local gpu_process = require("linux.gpu_process")
local gpu_cards = require("gpu.gpu_list")
local c_harfbuzz = require("c.harfbuzz")
local c_sqlite = require("c.sqlite")
local compose_files = require("input.compose_files")
local linux_clipboards = require("linux.clipboards")
local linux_worker_process = require("linux.worker_process")
local pixel_images = require("draw.pixel_image")
local worker_processes = require("worker_process")
local connections = require("linux.connections")
local linux_desktops = require("linux.desktops")
local streams = require("net.streams")
local c_tls = require("c.tls")
local cursor_theme = require("wayland.cursor_theme")
local databases = require("linux.databases")
local dbus = require("input.dbus")
local dbus_connection = require("dbus.connection")
local dbus_notes = require("dbus.notes")
local folders = require("folders.disk_folder")
local watching = require("linux.watcher")
local dbus_service = require("dbus.service")
local dbus_value = require("input.dbus_value")
local descriptors = require("linux.descriptors")
local files = require("linux.files")
local linux_media = require("linux.media")
local players = require("video.video_player")
local linux_fonts = require("linux.fonts")
local garbages = require("computer.idle_garbage_collection")
local glyphs = require("text.glyphs")
local http = require("net.http")
local ibus_address = require("input.ibus_address")
local inflate = require("inflate")
local input_method = require("input.input_method")
local keyboard = require("input.keyboard")
local languages = require("writing.languages")
local libc = require("c.libc")
local listeners = require("linux.listeners")
local locked = require("sandboxed_process.process")
local linux_sandboxed_process = require("linux.sandboxed_process")
local memories = require("bind.memory")
local linux_network = require("linux.network")
local single_instance = require("linux.single_instance")
local outline = require("text.glyph_rasterizer")
local paint = require("text.color_glyphs")
local on_disk_files = require("files.file_system")
local own_places = require("linux.app_folders")
local passing = require("files.temporary_files")
local saving = require("files.save_queue")
local path = require("path")
local png = require("draw.png_decoder")
local processes = require("linux.processes")
local servers = require("web.server")
local sockets = require("linux.sockets")
local keepers = require("object_store.open_store")
local indexes = require("search.indexes")
local file_system_info = require("linux.file_system_info")
local staying = require("files.permanent_drives")
local sound = require("audio_io.pulse_sound_output")
local thumbnails = require("image.thumbnails")
local endings = require("linux.termination_signals")
local trash = require("linux.trash")
local zones = require("times.time_zones")
local desktop_shade = require("ui.desktop_color_scheme")
local portal_keys = require("keys.portal_keys")
local result_types = require("results")
local desktop_stillness = require("ui.desktop_reduced_motion")
local folder = require("folders.folder")
local places = require("window.window_role")
local tagged = require("wayland.toplevel_tag_pinning")
local tree_sitter_highlighter = require("writing.tree_sitter_highlighter")
local lasting = require("wayland.reconnecting_window")
local connections_to = require("wayland.connection")
local window = require("wayland.window")
local windows = require("window.window")

-- Bytes of glyph images kept: several screens of text at high density.
local GLYPH_BYTES = 32 * 1024 * 1024
-- How long an input method's bus may take to answer (ms); the window waits.
local BUS_MS = 250

--: Options = { collector = garbages.LuaCollector, index_keeping = Optional(String), c = libc.Library, hb = c_harfbuzz.Library, sqlite = Optional(c_sqlite.Library), tls = Optional(c_tls.Library), memory = memories.Memory, share = descriptors.MapSharedMemory, architecture = String, getenv = Function({ String }, { Optional(String) }), root = String, app_id = String, mixer_name = Optional(String), name = Optional(String), log = Function({ String }, {}) }
--: Which = OneOf("state", "cache", "data", "settings")
--: extends(connections.SocketConnection, servers.Connection)
--: extends(listeners.SocketListener, servers.Listener)
--: extends(inflate.Decoder, http.ContentDecoder)

-- Apart from what follows, because a function of LuaJIT can use at most 60 locals of those around it.
local function watched_folders(about, start, now_ms, is_low, met)
	--: is(about, watching.WatcherDependencies); is(start, worker_processes.StartWorkerProcess); is(now_ms, Function({}, { Number })); is(is_low, Optional(Boolean)); is(met, Optional(Function({ String, on_disk_files.FileStatus }, {})))
	--: returns(folders.DiskFolders)
	local watch = watching.create_watcher(about)
	local disk = folders({ start_worker_process = start, schedule = about.socket_event_loop.schedule, now_ms = now_ms, watch_folder = watch.watch_file, is_low_priority = is_low, on_entry_found = met })
	return { get_folder = disk.get_folder, copy_entry = disk.copy_entry, move_entry_by_copying = disk.move_entry_by_copying, read_compact_listing = disk.read_compact_listing, move_entries = disk.move_entries, read_folder_summary = disk.read_folder_summary, measure_disk_usage = disk.measure_disk_usage, close = function()
		disk.close()
		watch.close()
	end }
end

return function(opts)
	--: is(opts, Options)
	local log, memory = opts.log, opts.memory
	local process, file = processes.create_process_functions(opts.c), files(opts.c, memory)
	local socket = sockets.create_socket_event_loop(opts.c, memory, log)
	local descriptor = descriptors.create_descriptor_functions(opts.c, memory, socket.watch_descriptor, opts.share)
	local unpacker = inflate(memory)
	local images = png(memory, unpacker)
	local outlines = outline(memory)
	local images_of_glyphs = glyphs(outlines, paint(memory, outlines, images), GLYPH_BYTES, memory)

	local function env(name)
		local v = opts.getenv(name)
		return v ~= "" and v or nil
	end
	-- getenv for the variables names (separated by spaces) alone.
	local function variables(names)
		--: is(names, String)
		--: returns(Function({ String }, { Optional(String) }))
		local allowed = {}
		for name in names:gmatch("%S+") do allowed[name] = true end
		return function(name)
			if not allowed[name] then error(name .. " isn't one of " .. names) end
			return opts.getenv(name)
		end
	end
	local home, own_name = env("HOME") or "/", opts.name
	local own = own_places(opts.c, memory, file, opts.getenv, own_name)
	local base, own_place = own.folder_of_all, own.resolve_app_folder
	local function own_path(which)
		--: is(which, Which)
		--: returns(Optional(String), Optional(String))
		local place, why = own_place(which)
		return place and place.place_path, why
	end

	local function own_directory(which)
		--: is(which, Which)
		--: returns(Optional(String), Optional(String))
		local directory, trouble = own_path(which)
		if not directory then return nil, trouble end
		local ok, why = file.create_private_directories(directory)
		return ok and directory or nil, why
	end

	local on_disk = file.get_file_system()

	-- tzset(3)
	local function zone()
		--: returns(Optional(String))
		local name = (env("TZ") or ""):gsub("^:", "")
		local from = name == "" and "/etc/localtime" or path.is_absolute(name) and name or "/usr/share/zoneinfo/" .. name
		return (file.read_file(from))
	end

	-- The locale of characters and the language of the text shown.
	local locale = env("LC_ALL") or env("LC_CTYPE") or env("LANG") or "C"

	local cache = own_path("cache")
	-- What fontconfig reads of the environment.
	local font_variables = "FONTCONFIG_FILE FONTCONFIG_PATH HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS"
	local fonts = linux_fonts.open_system_fonts({ c = opts.c, harfbuzz_library = opts.hb, memory = memory, locale = locale, cache_file_path = cache and path.join(cache, "fonts") or nil, log = log,
		getenv = variables(font_variables) })

	local random = file.random
	local start_worker_process = linux_worker_process.create_worker_process_starter({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket_event_loop = socket, now_ms = process.now_ms })

	local function read_file(p) return (file.read_file(p)) end

	local bus = dbus({ connect = function(place, abstract) if abstract then return socket.connect_to_abstract_name(place) end return socket.connect_to_path(place) end, watch = function(fd, handler) socket.watch_descriptor(fd, handler) end,
		uid = process.get_user_id(), now_ms = process.now_ms, memory = memory })
	local function connect_bus(address)
		--: is(address, Optional(String))
		--: returns(Optional(dbus.Conn))
		return address and (bus.connect(address, BUS_MS))
	end
	local function session_bus() return connect_bus(env("DBUS_SESSION_BUS_ADDRESS")) end

	local connect_any = dbus_connection({ sockets = socket, now_ms = process.now_ms, uid = process.get_user_id(), memory = memory, log = log,
		close = function(fd) opts.c.close(fd) end })
	local function open_bus(which)
		--: is(which, OneOf("session", "system"))
		--: returns(dbus_service.Bus)
		-- "Well-known Message Bus Instances". Where nothing says where that of the session is, systemd has it there (sd_bus_open_user.3).
		local runtime = env("XDG_RUNTIME_DIR")
		local address = which == "system" and (env("DBUS_SYSTEM_BUS_ADDRESS") or "unix:path=/run/dbus/system_bus_socket;unix:path=/var/run/dbus/system_bus_socket")
			or env("DBUS_SESSION_BUS_ADDRESS") or runtime and "unix:path=" .. runtime .. "/bus" or ""
		return dbus_service(connect_any(address), dbus_notes)
	end

	-- The session bus knows its address, unless the environment has another.
	local function accessibility_bus()
		local address = env("AT_SPI_BUS_ADDRESS")
		local session = not address and session_bus()
		if session then
			local answered = false
			session:call("org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus", "GetAddress", "", {}, function(reply)
				--: is(reply, dbus.Reply)
				answered, address = true, reply.ok and dbus_value.as_text(reply.body[1]) or nil
			end)
			session:pump_until(function() return answered end, BUS_MS)
			session:close()
		end
		return connect_bus(address)
	end

	local function connect_sound()
		--: returns(Optional(sockets.Socket), Optional(String))
		-- PulseAudio 17, src/pulse/context.c, try_next_connection, and src/pulsecore/parseaddr.c: servers separated by
		-- spaces, of which the first that can be reached is taken, each maybe after the "{id}" of the machine it's for.
		local servers = env("PULSE_SERVER")
		if servers then
			local reasons = {}
			for server in servers:gmatch("%S+") do
				local place = server:gsub("^{.-}", ""):gsub("^unix:", "")
				local connection, why = nil, "only socket files are supported, not " .. place
				if path.is_absolute(place) then connection, why = socket.connect_to_path_without_waiting(place) end
				if connection then return connection end
				reasons[#reasons + 1] = why
			end
			return nil, "PULSE_SERVER: " .. table.concat(reasons, "; ")
		end
		local dir = env("PULSE_RUNTIME_PATH")
		local runtime = env("XDG_RUNTIME_DIR")
		if not dir and runtime then dir = path.join(runtime, "pulse") end
		if not dir then return nil, "no sound server: XDG_RUNTIME_DIR isn't set" end
		return socket.connect_to_path_without_waiting(path.join(dir, "native"))
	end

	-- A PulseAudio that has just accepted a connection doesn't yet see whose it is, and only a key lets it in for sure.
	-- PulseAudio 17, src/pulse/client-conf.c, pa_client_conf_load_cookie, says where it is.
	local function sound_key()
		--: returns(Optional(String))
		local places, config, home = {}, env("XDG_CONFIG_HOME"), env("HOME")
		places[#places + 1] = env("PULSE_COOKIE")
		if not config and home then config = path.join(home, ".config") end
		if config then places[#places + 1] = path.join(config, "pulse/cookie") end
		if home then places[#places + 1] = path.join(home, ".pulse-cookie") end
		for _, place in ipairs(places) do
			local key = file.read_file(place)
			if key then return key end
		end
		return nil
	end

	-- PipeWire 1.6, src/modules/module-protocol-native/local-socket.c: PIPEWIRE_REMOTE is a path or a name in the runtime directory, which is the first that is set of these.
	local function connect_pipewire()
		--: returns(Optional(sockets.Socket), Optional(String))
		local name = env("PIPEWIRE_REMOTE") or "pipewire-0"
		if not path.is_absolute(name) then
			local dir = env("PIPEWIRE_RUNTIME_DIR") or env("XDG_RUNTIME_DIR")
			if not dir then return nil, "no PipeWire server found: XDG_RUNTIME_DIR isn't set" end
			name = path.join(dir, name)
		end
		local connection = socket.connect_to_path_without_waiting(name)
		if not connection then return nil, "no PipeWire server found" end
		return connection
	end

	local function connect_compositor()
		--: returns(Optional(sockets.Socket), Optional(String))
		local name = env("WAYLAND_DISPLAY")
		if not name then return nil, "no Wayland compositor: WAYLAND_DISPLAY isn't set" end
		if not path.is_absolute(name) then
			local dir = env("XDG_RUNTIME_DIR")
			if not dir then return nil, "no Wayland compositor: XDG_RUNTIME_DIR isn't set" end
			name = path.join(dir, name)
		end
		return socket.connect_to_path(name)
	end

	-- Whether GNOME's extension for that runs.
	local function pins_by_tags()
		--: returns(Boolean)
		local bus, is_there, is_answered = session_bus(), false, false
		if not bus then return false end
		local asked = { dbus_value.text(tagged.BUS_NAME) } --: is(asked, List(dbus_value.Value))
		bus:call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", asked, function(reply)
			--: is(reply, dbus.Reply)
			is_answered, is_there = true, reply.ok and dbus_value.as_flag(reply.body[1]) == true
		end)
		bus:pump_until(function() return is_answered end, BUS_MS)
		bus:close()
		return is_there
	end

	local desktops = linux_desktops.connect_to_desktops({ c = opts.c, memory = memory, socket_event_loop = socket, getenv = env, files = on_disk, is_process_alive = process.is_process_alive,
		now_ms = process.now_ms, connect_to_session_bus = function() return open_bus("session") end, desktop_scripts_path = opts.root .. "/data", log = log })
	-- As popups.choose() has it.
	local popups_way = "by_desktop"
	local function attaches()
		--: returns(Boolean)
		local other = desktops.get_other_desktop()
		return popups_way == "part_of_window" or popups_way == "by_desktop" and other ~= nil and other.popups_over_windows
	end

	local function problem_with_window(where)
		--: is(where, places.WindowRole)
		--: returns(Optional(String))
		local connection, err = connect_compositor()
		if not connection then return err or "no Wayland compositor" end
		return window.problem_with(connection, descriptor.close, pins_by_tags, where)
	end

	-- Its process starts with the first window.
	local wanted_gpu = opts.getenv("DRAWS_ON")
	local window_gpu_process, on_gpu_unusable = nil, function(_, _) end
	--: is(window_gpu_process, Optional(gpu_process.GpuProcess)); is(on_gpu_unusable, Function({ String, Boolean }, {}))
	local function get_window_gpu_process()
		--: returns(gpu_process.GpuProcess)
		local existing_gpu_process = window_gpu_process
		if existing_gpu_process then return existing_gpu_process end
		local own_gpu_process = gpu_process.create_gpu_process({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket_event_loop = socket, now_ms = process.now_ms, log = log, files = file,
			getenv = opts.getenv, on_unusable = function(error_message, has_drawn) on_gpu_unusable(error_message, has_drawn or wanted_gpu ~= nil) end, get_shader_cache_path = function()
				local directory = own_directory("cache")
				local inside = directory and path.join(directory, "shaders")
				return inside and file.create_private_directories(inside) and inside or nil
			-- By then the first window is there. If the card took over during the start, its first picture came 30 ms later, as everything is recorded anew then.
			end, first_start_delay_ms = 1000 })
		window_gpu_process = own_gpu_process
		if wanted_gpu then own_gpu_process:select_gpu(wanted_gpu) end
		return own_gpu_process
	end


	-- Every connection that may still be open: one outlives its window while something that was copied there is on the clipboard.
	local connected = {} --: is(connected, List(connections_to.Connection))
	local function start_connection()
		--: returns(Optional(connections_to.Connection), Optional(String))
		local connection, err = connect_compositor()
		if not connection then return nil, err end
		local conn = connections_to(connection, descriptor.close)
		-- A window's poll reads its own socket; this is for the polls of other windows, and for a connection that has outlived its window.
		if connection.fd then socket.watch_descriptor(connection.fd, function() conn:serve() end) end
		for i = #connected, 1, -1 do
			local one = connected[i]
			if one and one.dead then table.remove(connected, i) end
		end
		connected[#connected + 1] = conn
		return conn
	end
	local function is_lending()
		--: returns(Boolean)
		local is_so = false
		for i = #connected, 1, -1 do
			local conn = connected[i]
			if conn and conn.dead then table.remove(connected, i) elseif conn and conn.lends and conn.should_stay_connected then is_so = true end
		end
		return is_so
	end
	local function open_once(conn, o, where, again)
		--: is(conn, connections_to.Connection); is(again, Boolean)
		--: is(o, windows.WindowOptions)
		--: is(where, Optional(places.WindowRole))
		conn:await()
		local compose = compose_files({ locale = locale, read_file = read_file,
			getenv = variables("XCOMPOSEFILE XLOCALEDIR XDG_DATA_DIRS XDG_CONFIG_HOME HOME"),
			decompress = function(data, max_size) return (unpacker.decompress(data, max_size)) end, copy = opts.root .. "/data/x11-locale" })
		return window.open({
			app_id = opts.app_id, hyprland = desktops.get_hyprland(again), desktop = desktops.get_other_desktop(), attaches = attaches, reads_tags = pins_by_tags, conn = conn, descriptors = descriptor, memory = memory, now_ms = process.now_ms, log = log,
			glyphs = images_of_glyphs, card = get_window_gpu_process(),
			read_keymap = function(text)
				return keyboard.from_text(text, function()
					local t, why = compose.load()
					if not t then log("no Compose sequences: " .. tostring(why)) end
					return t
				end)
			end,
			cursor_image = cursor_theme.new(
				variables("XCURSOR_THEME XCURSOR_SIZE XCURSOR_PATH HOME XDG_DATA_HOME XDG_DATA_DIRS"), read_file),
			input_method = function(callbacks)
				return input_method.new({
					program = opts.app_id, now_ms = process.now_ms,
					session_bus = session_bus,
					ibus = function()
						local vars = variables("IBUS_ADDRESS IBUS_ADDRESS_FILE WAYLAND_DISPLAY XDG_CONFIG_HOME HOME")
						return connect_bus(ibus_address(vars, file.read_file, process.is_process_alive))
					end,
				}, callbacks)
			end,
		}, { title = o.title, width = o.width, height = o.height, min_width = o.min_width, min_height = o.min_height, compute_initial_size = o.compute_initial_size, constrain_size = o.constrain_size, session = o.session,
			should_report_touch_events = o.should_report_touch_events, is_undecorated_and_transparent = o.is_undecorated_and_transparent, prefers_floating = o.prefers_floating }, where)
	end
	--: is(open_once, lasting.OpenWindowFunction)
	local function open_window(o, where)
		--: is(o, windows.WindowOptions)
		--: is(where, Optional(places.WindowRole))
		return lasting({ connect = start_connection, open = open_once, now_ms = process.now_ms, wait = socket.wait_for_events }, o, where)
	end

	local listen = listeners.create_listen_function(opts.c, memory, socket, log)

	local start = locked({ start_process = linux_sandboxed_process.create_sandboxed_process_starter({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket_event_loop = socket, read_file = read_file, now_ms = process.now_ms }), schedule = socket.schedule,
		now_ms = process.now_ms, log = log })

	local output = sound.create_sound_output({ connect = connect_sound, read_cookie = sound_key, watch = socket.watch_descriptor, schedule = socket.schedule, now_ms = process.now_ms, memory = memory,
		log = log, app_name = opts.mixer_name or opts.app_id, app_id = opts.app_id })

	local own_data = own_path("data")
	local media = linux_media.create_media({ files = on_disk, memory = memory, root = opts.root, event_loop = { schedule = socket.schedule, wait = socket.wait_for_events }, start_process = start, now_ms = process.now_ms },
		opts.architecture, own_data and own_data .. "/libraries", { family_face = fonts.load_family_face, preferred_face = fonts.load_preferred_face, list = function(faces, more) return fonts.create_font_list(faces, more) end }, process.now_unix_seconds)

	local model_support = require("linux.models").create_model_support({ gpu_process_options = { c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket_event_loop = socket, now_ms = process.now_ms,
		log = log, files = file, getenv = opts.getenv, on_unusable = function(error_message) log("graphics card for models: " .. error_message) end, get_shader_cache_path = function() return nil end },
		create_shared_memory = function(size) return descriptor.create_shared_memory("model", size) end, initial_gpu = wanted_gpu or "none", get_compositor_gpu = function() return get_window_gpu_process():get_compositor_gpu() end, model_files = on_disk,
		reader_options = { start = start, memory = memory, root = opts.root, schedule = socket.schedule, now_ms = process.now_ms } })

	local sqlite = opts.sqlite
	local open_store = sqlite and keepers({ start_worker_process = start_worker_process, memory = memory, library = sqlite, schedule = socket.schedule, files = on_disk,
		random_bytes = random, now_unix_seconds = process.now_unix_seconds, now_ms = process.now_ms, log = log })
		or function() return nil, "this app was started without SQLite" end
	local capacity = resource_availability.create_resource_availability({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms })
	local index = indexes({ maintenance_script_path = opts.index_keeping, start_worker_process = start_worker_process, schedule = socket.schedule, now_ms = process.now_ms, log = log })

	local place_of = file_system_info.create_storage_properties_function(on_disk)

	local garbage = garbages.create_idle_garbage_collection(opts.collector, process.now_ms)

	local computer = {
		getenv = opts.getenv,
		list_environment = function()
			local out = {} --: is(out, List(String))
			for one in (read_file("/proc/self/environ") or ""):gmatch("%Z+") do out[#out + 1] = one end
			return out
		end,
		create_idle_garbage_collector = garbage.create_idle_garbage_collector,
		collect_garbage_for_ms = garbage.collect_garbage_for_ms,
		set_frequent_garbage_collection = garbage.set_frequent_garbage_collection,
		now_ms = process.now_ms,
		memory = memory,
		fonts = fonts,
		glyphs = images_of_glyphs,
		locale = locale,
		open_window = open_window,
		find_window_role_error = problem_with_window,
		get_desktop_window_service = desktops.get_desktop_window_service,
		set_windows_hidden = desktops.set_windows_hidden,
		list_desktop_windows = desktops.list_desktop_windows,
		replace_file = file.replace_file,
		open_object_store = open_store,
		system_clipboards = linux_clipboards.create_system_clipboards({ app_id = opts.app_id, other_desktop = desktops.get_other_desktop(), c = opts.c, memory = memory, socket_event_loop = socket, getenv = env, files = on_disk, log = log, connect_to_wayland = start_connection, descriptor_functions = descriptor, now_ms = process.now_ms }),
		open_index = index.open,
		open_database = databases.create_database_opener({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms, log = log }),
		libarchive = require("linux.libarchive_process").create_system_libarchive({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms, log = log }, env),
		get_storage_properties = place_of,
		popup_mode_selector = { select_popup_mode = function(way)
			--: is(way, String)
			popups_way = way
		end },
		gpu_selector = {
			list_gpus = function() return gpu_cards.list({ list_directory = file.list_directory, read_file = file.read_file }) end,
			is_gpu_rendering = function() return window_gpu_process ~= nil and window_gpu_process:can_share_images(nil, nil) end,
			select_gpu = function(gpu, on_unusable)
				--: is(gpu, String); is(on_unusable, Function({ String, Boolean }, {}))
				on_gpu_unusable = on_unusable
				if not wanted_gpu then
					get_window_gpu_process():select_gpu(gpu)
					model_support.select_gpu(gpu)
				end
			end,
		},
		sound_output_device = output,
		pdf_support = require("pdf.open_pdf")({ start = start, files = on_disk, memory = memory, root = opts.root, schedule = socket.schedule, now_ms = process.now_ms, platform = "linux-" .. opts.architecture, folder = own_data and own_data .. "/libraries" }),
		font_reader = require("font.font_reader").create_font_reader({ start_sandboxed_process = start, files = on_disk, memory = memory, program_folder_path = opts.root, schedule = socket.schedule, now_ms = process.now_ms }),
		user_font_folder_path = path.join(base("data"), "fonts"),
		open_video = media.open_video,
		open_image_source = media.image_reader.open_image,
		read_image = media.image_reader.read_image,
		image_encoder = media.image_encoder,
		read_3d_model = model_support.read_3d_model,
		set_3d_model_limits = model_support.set_3d_model_limits,
		model_gpu_process = model_support.model_gpu_process,
		syntax_languages = languages.list_built_in_languages(opts.root .. "/data/languages", opts.root .. "/native/linux-" .. opts.architecture .. "/languages", ".so.gz"),
		create_last_commit_source = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			return require("repositories.git_commit")({ start = start, files = on_disk, memory = memory, root = opts.root, get_folder = at, schedule = socket.schedule, now_ms = process.now_ms, log = log })
		end,
		create_syntax_highlighter = function(list)
			--: is(list, Function({}, { List(languages.Language) }))
			return tree_sitter_highlighter.create_tree_sitter_highlighter({ files = on_disk, memory = memory, root = opts.root, start = start, schedule = socket.schedule, now_ms = process.now_ms, list_languages = list, log = log })
		end,
		play_video = players({ memory = memory, sound_output = output, schedule = socket.schedule, now_ms = process.now_ms }),
		wait_for_events = socket.wait_for_events,
		schedule = socket.schedule,
		list_local_ip_addresses = function() return local_ip_addresses.list_local_ip_addresses(read_file) end,
		web_server = servers.new({ listen = listen, schedule = socket.schedule, memory = memory, now_ms = process.now_ms, now_unix_seconds = process.now_unix_seconds, random_bytes = random, log = log }),
		connect_dbus = open_bus,
		network = linux_network.create_network({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms, now_unix_seconds = process.now_unix_seconds, read_file = function(path) return (file.read_file(path)) end, random_bytes = random, create_content_decoder = unpacker.create_decoder, tls_library = opts.tls }),
		files = on_disk,
		create_app_folder = own_directory,
		-- While it's held, a request to end the program waits.
		set_termination_deferred = endings.create_termination_signals(opts.c).set_termination_deferred,
		find_app_folder_path = own_path,
		app_folders = own,
		replace_database_file = sqlite and function(from, to, coming) return require("object_store.replace_database_file")(sqlite, on_disk, from, to, coming) end or nil,
		home_folder_path = home,
		create_trash = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			local clock = zone()
			return trash({ at = at, files = on_disk, home = home, data = base("data"), user = opts.c.getuid(), zone = clock and zones.parse_tzif("here", clock) or zones.utc, now_unix_seconds = process.now_unix_seconds, later = function(run) socket.schedule(run, process.now_ms()) end })
		end,
		subscribe_to_dark_mode = function(told)
			--: is(told, Function({ Boolean }, {}))
			return desktop_shade.watch_dark_color_preference(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		create_application_list = function(folder_at)
			--: is(folder_at, Function({ String }, { folder.Folder }))
			local tools = { now_ms = process.now_ms, schedule = socket.schedule } --: is(tools, result_types.EventLoop)
			return require("applications.on_linux")({ event_loop = tools, spawn = require("linux.detached_process").create_detached_process_starter(opts.c, memory, tools), getenv = opts.getenv, find_file_type = file.find_file_type, read_file = file.read_file, get_folder = folder_at })
		end,
		cpu_architecture = opts.architecture, installed_programs = {
			get_program_state = function(where)
				--: is(where, String)
				if where:find("\0", 1, true) then return "missing" end
				local kind = file.find_file_type(where)
				if not kind then return "missing" end
				return kind == "file" and opts.c.access(where, opts.c.X_OK) and "runs" or "not_executable"
			end,
			list_search_path_folders = function()
				local out = {} --: is(out, List(String))
				for one in (opts.getenv("PATH") or ""):gmatch("[^:]+") do out[#out + 1] = one end
				return out
			end,
		},
		create_command_runner = function(wall)
			--: is(wall, Optional(String))
			-- Where distributions have programs and what they load (Filesystem Hierarchy Standard 3.0; /nix/store on NixOS).
			return require("linux.commands").create_command_runner({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms, environment = {}, sandbox = wall and { bubblewrap_path = wall, always_readable_paths = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } } or nil })
		end,
		-- By require, as this function has all the locals of those around it that LuaJIT lets it use.
		create_terminal_process_starter = function() return require("linux.terminal_programs").create_terminal_process_starter({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms, watch_process = require("linux.watcher").create_watcher({ c = opts.c, memory = memory, socket_event_loop = socket }).watch_process }) end,
		connect_global_shortcuts = function() return portal_keys({ now_ms = process.now_ms, schedule = socket.schedule }, open_bus("session").service("org.freedesktop.portal.Desktop"), opts.app_id) end,
		capture_all_screens = function(told)
			--: is(told, Function({ Optional(Map(String, pixel_images.PixelImage)), Optional(String) }, {}))
			local conn, why = start_connection()
			if not conn then return told(nil, why) end
			require("wayland.screen_pictures").capture_screens({ conn = conn, shared_memory = function(size) return descriptor.create_shared_memory("screen", size) end, memory = memory }, told)
		end,
		is_serving_clipboard = is_lending,
		create_screen_capturer = function()
			return require("wayland.screen_pictures").capturing(start_connection, function(size) return descriptor.create_shared_memory("screen", size) end, memory)
		end,
		pick_color = function(told)
			--: is(told, Function({ Optional(Number), Optional(String) }, {}))
			require("screens.desktop_color_picker").pick_color(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		open_url_with_default_app = function(address, told)
			--: is(address, String); is(told, Function({ Optional(String) }, {}))
			require("screens.web_address_opener").open_web_address(open_bus("session").service("org.freedesktop.portal.Desktop"), address, told)
		end,
		subscribe_to_reduced_motion = function(told)
			--: is(told, Function({ Boolean }, {}))
			return desktop_stillness.watch_reduced_motion_preference(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		read_time_zone_file = zone,
		open_preview_cache = function(o)
			--: is(o, abilities.PreviewStoreOptions)
			local own, why = own_directory("cache")
			if not own then return nil, why end
			return thumbnails.create_thumbnail_cache({ files = on_disk, get_storage_properties = place_of, permanent_drives = o.permanent_drives, memory = memory, event_loop = { now_ms = process.now_ms, schedule = socket.schedule }, now_unix_seconds = process.now_unix_seconds, root = own .. "/thumbnails", private_folder_path = own .. "/small looks",
				name = opts.app_id, get_max_byte_count = o.get_max_size_bytes, log = log })
		end,
		find_power_supply = capacity.find_power_supply,
		find_free_disk_bytes = capacity.find_free_disk_bytes,
		get_max_watched_folders = capacity.get_max_watched_folders,
		sound_graph = require("audio_io.pipewire_sound_graph")({ connect = connect_pipewire, watch = socket.watch_descriptor, memory = memory, close_descriptor = function(fd) opts.c.close(fd) end, event_loop = { now_ms = process.now_ms, schedule = socket.schedule },
			app_name = opts.mixer_name or opts.app_id, subscribe_to_peak_levels = require("audio_io.pulse_peak_meters").create_peak_meters({ connect = connect_sound, read_cookie = sound_key, watch = socket.watch_descriptor, memory = memory, app_name = opts.mixer_name or opts.app_id, app_id = opts.app_id }) }),
		open_disks = require("linux.drives").create_disks_opener({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms, connect_to_system_bus = function() return open_bus("system") end }),
		create_process_listing = require("linux.running_rows").create_process_listing_opener({ c = opts.c, memory = memory, socket_event_loop = socket, now_ms = process.now_ms, root = opts.root }),
		start_image_converter = function(quality)
			--: is(quality, Optional(Number))
			--: returns(Optional(streams.Stream), Optional(String))
			return media.start_image_converter(start_worker_process, quality, { libraries_folder = own_data and own_data .. "/libraries", known_fonts_file = cache and path.join(cache, "fonts") or nil, system_locale = locale, font_variables = {} }, font_variables, opts.getenv)
		end,
		get_available_capacity = capacity.get_available_capacity,
		start_page_builder = function(to)
			--: is(to, String)
			return start_worker_process("start=annotated_lua.page_companion", { to })
		end,
		create_save_queue = function(told)
			--: is(told, Optional(Function({ String, Boolean }, {})))
			return saving({ start = start_worker_process, files = on_disk, memory = memory, wait = socket.wait_for_events, log = log, on_write_failure_changed = told })
		end,
		create_disk_folders = function(is_low, met)
			--: is(is_low, Optional(Boolean)); is(met, Optional(Function({ String, on_disk_files.FileStatus }, {})))
			return watched_folders({ c = opts.c, memory = memory, socket_event_loop = socket }, start_worker_process, process.now_ms, is_low, met)
		end,
		acquire_single_instance = single_instance.create_single_instance_function(opts.c, memory, socket, log),
		serve_requests = require("linux.request_socket").create_request_server(opts.c, memory, socket, log),
		random_bytes = random,
		find_launch_token = function() return env("XDG_ACTIVATION_TOKEN") end,
		now_unix_seconds = process.now_unix_seconds,
		connect_accessibility_bus = accessibility_bus,
		create_desktop_tray = function()
			return require("tray.status_notifier")(function() return open_bus("session") end, opts.app_id, opts.c.getpid(), function(f) socket.schedule(f, process.now_ms()) end)
		end,
		-- A desktop entry says it once for all users, and the desktop's settings choose.
		find_file_association = nil,
	} --: is_whole(computer, abilities.Computer)
	return computer
end
