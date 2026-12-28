-- Everything the library uses of the system, for Linux, made of the C
-- libraries and handed to each part that uses it. Whoever holds what this
-- returns holds what that gives, and nothing else here gives any.
--
--   system(opts) -> sys; opts:
--     c, hb: the C library and HarfBuzz (c.libc, c.harfbuzz)
--     memory: bind.memory; share: bind.core's
--     sqlite: c.sqlite, or nil for a program that opens no store
--     architecture: "x86_64" or "aarch64"
--     getenv(name) -> an environment variable, or nil
--     root: the directory that holds native/ and data/
--     app_id: the program's id, for the compositor, input methods and the sound server
--     name: what this program's own directories are called, or nil for none. What is known of the system's fonts is kept there; without, each start
--       reads them all when it first needs them
--     DRAWS_ON in the environment: which graphics card draws windows, as choose() of linux.card has it. It overrides graphics.choose()
--     log(message): told of what goes wrong without stopping anything
--   sys:
--     graphics: list() -> the graphics cards (gpu.cards); choose(which, told): which of them draws windows, as in linux.card. At first, none does;
--       draws(): whether one does now
--     popups: choose(way): how what is beside a window is shown: "by_desktop": as popups, or as parts of the window on a desktop that draws popups above all windows (wayland.placing's
--       popups_over_windows); "popups"; "part_of_window": that wherever the desktop says where windows are. At first "by_desktop"
--     now_ms(): a monotonic clock, milliseconds
--     memory: bind.memory
--     fonts: text.fonts; fonts.face reads any file it is given the path of
--     glyphs: text.glyphs, for draw.list's replay
--     locale: the person's, such as "ja_JP.UTF-8", or on Windows "ja-JP"
--     decode_png(data) -> a surface (draw.raster), or nil and why (draw.png)
--     stands() -> window.stands' Stands, or nil where the desktop doesn't tell where windows are
--     set_windows_hidden(is_hidden, done): linux.desktops' set_hidden
--     problem_with_window(where) -> why no window can be there, by window.places, or nil
--     open_window(opts, where) -> window.window, or nil and why; where: as window.window takes it, nil: an ordinary one; opts: { title,
--       width, height, min_width, min_height } (logical pixels), and touch, bare and floats, as
--       window.window takes it. What
--       arrives for one window ends the wait of another's poll
--     replace_file(path, bytes, may_be_lost) -> true, or nil and why: all of it or nothing (files.on_disk). It waits for the disk
--     saving() -> a files.saving, which saves the program's own files without waiting for the disk
--     clipboards: linux.clipboards': open(can_start_x11) -> clipboard.system_clipboard's SystemClipboard, or nil if this desktop has none for programs without focus. can_start_x11: XWayland may be started for it
--     open_store(path) -> a keeper of things.store, or nil and why; makes the file, not its directory. What takes long goes on in
--       another process, and while the program waits for something (things.keepers)
--     opts.index_keeping: finding.indexes' keeping, or nil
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
--     problem_with_films(): why there can't be any, for people, or nil; sound alone can always be played
--     open_film(from, done): film.film's open, for films, and files with sound alone. from: { path } or
--       { bytes }. done(film, why) is called while the program waits for something
--     play_film(film, options): film.player's play, with the sound above
--     languages: those of texts that come with it (writing.languages). colorer(list) -> a writing.colorer for these texts, whose grammars run in processes of their own. list(): the languages by now
--     last_commit(at) -> a files.earlier Earlier: what files had in the last commit of their Git repository. at: as disk_folders has it
--     listen(port, on_connection) -> linux.listeners' Listener, which takes connections from this machine
--       only, or nil and why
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
--     build_page(to) -> a stream to the process that writes the program of the app's web page to that file, or nil and why. It answers as lua/everything/page_start.lua says
--     own_directory(which) -> the path of a directory that only this program uses, which is there then, or nil and why. which: "state", for what has to
--       last, "cache", for what can be made again, "data", for what people keep with it, or "settings". own_path(which): the same, and it needn't be there
--     home: the path of the person's own directory
--     trash(at) -> files.trash' Trash. at: as disk_folders has it
--     hear_shade(told) -> stop. told(is_dark): whether the desktop is dark, once that is known and whenever it changes; nothing is told where nobody knows
--     applications(folder_at) -> application.Applications: the programs of the desktop's menu, each of which can be started (applications.on_linux). folder_at: on_disk's at.
--       No command can be given: only what the menu's files name
--     installed: commands.installed's Installed, by the PATH that this program was started with
--     terminal_programs() -> terminals.starting's start: runs programs in pseudoterminals, as the user, with all that the user may do
--     commands(wall) -> commands.running's Commands, which starts the programs it's asked to open. wall: the path of bubblewrap, in which each then runs: it reads the system's programs and
--       libraries and what it is handed, and nothing else; nil: they run as the user, with all that the user may do
--     keys() -> keys.keys' Keys: keys that the desktop lets this program have from anywhere, by its portal. Where there is none, following them is interrupted
--     is_lending() -> whether a connection without a window is still needed, as what was copied in the window is on the clipboard: until another program copies something, the program has to go on
--     capturing() -> screens.capturing's Capturing: pictures of the screens, by wlr-screencopy. What it can do here, its describe says
--     hear_stillness(told) -> stop. told(is_still): whether the desktop is set to show fewer animations, after each change; false before the first call
--     zone() -> the time zone of this computer, as a file of the IANA database has it (RFC 9636), for times.zones and schedules.local_times; nil if nobody knows
--     staying(path, saving) -> files.staying's Staying: which disks stay, as the person says, kept in that file
--     small_looks({ staying, most_bytes }) -> picture.looks' Looks: small pictures of what is on the disk, kept there, or nil and why. staying: as above, or nil. most_bytes(): so much of what this program made stays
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
--     passing(directory): files.passing's, for files that other programs are to have
--     accessibility_bus() -> a connection (input.dbus) to the bus of screen
--       readers, for the caller to close; nil if there is none
local addresses = require("linux.addresses")
local capacities = require("linux.capacities")
local cards = require("linux.card")
local gpu_cards = require("gpu.cards")
local c_harfbuzz = require("c.harfbuzz")
local c_sqlite = require("c.sqlite")
local compose_files = require("input.compose_files")
local clipboards = require("linux.clipboards")
local companions = require("linux.companions")
local starting = require("companions")
local connections = require("linux.connections")
local desktops_of = require("linux.desktops")
local streams = require("net.streams")
local c_tls = require("c.tls")
local cursor_theme = require("wayland.cursor_theme")
local databases = require("linux.databases")
local dbus = require("input.dbus")
local dbus_connection = require("dbus.connection")
local dbus_notes = require("dbus.notes")
local folders = require("folders.on_disk")
local watching = require("linux.watching")
local dbus_service = require("dbus.service")
local dbus_value = require("input.dbus_value")
local descriptors = require("linux.descriptors")
local files = require("linux.files")
local media_of = require("linux.media")
local players = require("film.player")
local fonts_of = require("linux.fonts")
local glyphs = require("text.glyphs")
local http = require("net.http")
local ibus_address = require("input.ibus_address")
local inflate = require("inflate")
local input_method = require("input.input_method")
local keyboard = require("input.keyboard")
local languages = require("writing.languages")
local libc = require("c.libc")
local listeners = require("linux.listeners")
local locked = require("locked.process")
local lockeds = require("linux.locked")
local memories = require("bind.memory")
local networks = require("linux.network")
local only_one = require("linux.only_one")
local outline = require("text.outline")
local paint = require("text.paint")
local on_disk_files = require("files.on_disk")
local passing = require("files.passing")
local saving = require("files.saving")
local path = require("path")
local png = require("draw.png")
local processes = require("linux.processes")
local servers = require("web.server")
local sockets = require("linux.sockets")
local keepers = require("things.keepers")
local indexes = require("finding.indexes")
local index_places = require("linux.places")
local staying = require("files.staying")
local sound = require("sound.output")
local thumbnails = require("picture.thumbnails")
local endings = require("linux.ending")
local trash = require("linux.trash")
local zones = require("times.zones")
local desktop_shade = require("ui.desktop_shade")
local raster = require("draw.raster")
local portal_keys = require("keys.portal_keys")
local result_types = require("results")
local desktop_stillness = require("ui.desktop_stillness")
local folder = require("folders.folder")
local places = require("window.places")
local tagged = require("wayland.tagged")
local tree_colors = require("writing.tree_colors")
local lasting = require("wayland.lasting")
local connections_to = require("wayland.connection")
local window = require("wayland.window")
local windows = require("window.window")

-- Bytes of glyph images kept: several screens of text at high density.
local GLYPH_BYTES = 32 * 1024 * 1024
-- How long an input method's bus may take to answer (ms); the window waits.
local BUS_MS = 250

--: Options = { index_keeping = Optional(String), c = libc.Library, hb = c_harfbuzz.Library, sqlite = Optional(c_sqlite.Library), tls = Optional(c_tls.Library), memory = memories.Memory, share = descriptors.Share, architecture = String, getenv = Function({ String }, { Optional(String) }), root = String, app_id = String, name = Optional(String), log = Function({ String }, {}) }
--: Which = OneOf("state", "cache", "data", "settings")
--: WindowOptions = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number), size = Optional(Function({ Optional(Number), Optional(Number) }, { Number, Number })), fit = Optional(Function({ Number, Number }, { Number, Number })), session = Optional(windows.Session), touch = Optional(Boolean), bare = Optional(Boolean), floats = Optional(Boolean) }
--: extends(WindowOptions, windows.Options)
--: extends(connections.Connection, servers.Connection)
--: extends(connections.Connection, streams.Stream)
--: extends(listeners.Listener, servers.Listener)
--: extends(inflate.Decoder, http.Decoder)

-- Apart from what follows, because a function of LuaJIT can use at most 60 locals of those around it.
local function watched_folders(about, start, now_ms, is_low, met)
	--: is(about, watching.Options); is(start, starting.Start); is(now_ms, Function({}, { Number })); is(is_low, Optional(Boolean)); is(met, Optional(Function({ String, on_disk_files.Status }, {})))
	local watch = watching(about)
	local disk = folders({ start = start, wake = about.socket.wake, now_ms = now_ms, watch = watch.file, is_low = is_low, met = met })
	return { at = disk.at, copy = disk.copy, outline = disk.outline, move_all = disk.move_all, glance = disk.glance, measure = disk.measure, close = function()
		disk.close()
		watch.close()
	end }
end

return function(opts)
	--: is(opts, Options)
	local log, memory = opts.log, opts.memory
	local process, file = processes(opts.c), files(opts.c, memory)
	local socket = sockets(opts.c, memory, log)
	local descriptor = descriptors(opts.c, memory, socket.watch, opts.share)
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
		local allowed = {}
		for name in names:gmatch("%S+") do allowed[name] = true end
		return function(name)
			if not allowed[name] then error(name .. " isn't one of " .. names) end
			return opts.getenv(name)
		end
	end
	-- XDG Base Directory Specification, 0.8
	local home, own_name = env("HOME") or "/", opts.name
	local function base(which)
		--: is(which, Which)
		if which == "state" then return env("XDG_STATE_HOME") or path.join(home, ".local/state") end
		if which == "cache" then return env("XDG_CACHE_HOME") or path.join(home, ".cache") end
		if which == "data" then return env("XDG_DATA_HOME") or path.join(home, ".local/share") end
		return env("XDG_CONFIG_HOME") or path.join(home, ".config")
	end
	--: is_function(base, { Which }, { String })
	local function own_path(which)
		--: is(which, Which)
		if not own_name then return nil, "this app has no directories of its own" end
		return path.join(base(which), own_name)
	end
	--: is_function(own_path, { Which }, { Optional(String), Optional(String) })

	local function own_directory(which)
		--: is(which, Which)
		local directory, trouble = own_path(which)
		if not directory then return nil, trouble end
		local ok, why = file.make_private(directory)
		return ok and directory or nil, why
	end
	--: is_function(own_directory, { Which }, { Optional(String), Optional(String) })

	local on_disk = file.on_disk()

	-- tzset(3)
	local function zone()
		local name = (env("TZ") or ""):gsub("^:", "")
		local from = name == "" and "/etc/localtime" or path.is_abs(name) and name or "/usr/share/zoneinfo/" .. name
		return (file.read_file(from))
	end
	--: is_function(zone, {}, { Optional(String) })

	-- The locale of characters and the language of the text shown.
	local locale = env("LC_ALL") or env("LC_CTYPE") or env("LANG") or "C"

	local cache = own_path("cache")
	local fonts = fonts_of({ c = opts.c, hb = opts.hb, memory = memory, locale = locale, kept_in = cache and path.join(cache, "fonts") or nil, log = log,
		getenv = variables("FONTCONFIG_FILE FONTCONFIG_PATH HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS") })

	local random = file.random
	local companion = companions.new({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms })

	local function read_file(p) return (file.read_file(p)) end

	local bus = dbus({ connect = function(place, abstract) return socket.connect(place, abstract) end, watch = function(fd, handler) socket.watch(fd, handler) end,
		uid = process.uid(), now_ms = process.now_ms, memory = memory })
	local function connect_bus(address)
		--: is(address, Optional(String))
		return address and (bus.connect(address, BUS_MS))
	end
	--: is_function(connect_bus, { Optional(String) }, { Optional(dbus.Conn) })
	local function session_bus() return connect_bus(env("DBUS_SESSION_BUS_ADDRESS")) end

	local connect_any = dbus_connection({ sockets = socket, now_ms = process.now_ms, uid = process.uid(), memory = memory, log = log,
		close = function(fd) opts.c.close(fd) end })
	local function open_bus(which)
		--: is(which, OneOf("session", "system"))
		-- "Well-known Message Bus Instances". Where nothing says where that of the session is, systemd has it there (sd_bus_open_user.3).
		local runtime = env("XDG_RUNTIME_DIR")
		local address = which == "system" and (env("DBUS_SYSTEM_BUS_ADDRESS") or "unix:path=/run/dbus/system_bus_socket;unix:path=/var/run/dbus/system_bus_socket")
			or env("DBUS_SESSION_BUS_ADDRESS") or runtime and "unix:path=" .. runtime .. "/bus" or ""
		return dbus_service(connect_any(address), dbus_notes)
	end
	--: is_function(open_bus, { OneOf("session", "system") }, { dbus_service.Bus })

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
		-- PulseAudio 17, src/pulse/context.c, try_next_connection, and src/pulsecore/parseaddr.c: servers separated by
		-- spaces, of which the first that can be reached is taken, each maybe after the "{id}" of the machine it's for.
		local servers = env("PULSE_SERVER")
		if servers then
			local reasons = {}
			for server in servers:gmatch("%S+") do
				local place = server:gsub("^{.-}", ""):gsub("^unix:", "")
				local connection, why = nil, "only socket files are supported, not " .. place
				if path.is_abs(place) then connection, why = socket.connect(place, false, true) end
				if connection then return connection end
				reasons[#reasons + 1] = why
			end
			return nil, "PULSE_SERVER: " .. table.concat(reasons, "; ")
		end
		local dir = env("PULSE_RUNTIME_PATH")
		local runtime = env("XDG_RUNTIME_DIR")
		if not dir and runtime then dir = path.join(runtime, "pulse") end
		if not dir then return nil, "no sound server: XDG_RUNTIME_DIR isn't set" end
		return socket.connect(path.join(dir, "native"), false, true)
	end
	--: is_function(connect_sound, {}, { Optional(sockets.Socket), Optional(String) })

	-- A PulseAudio that has just accepted a connection doesn't yet see whose it is, and only a key lets it in for sure.
	-- PulseAudio 17, src/pulse/client-conf.c, pa_client_conf_load_cookie, says where it is.
	local function sound_key()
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
	--: is_function(sound_key, {}, { Optional(String) })

	-- PipeWire 1.6, src/modules/module-protocol-native/local-socket.c: PIPEWIRE_REMOTE is a path or a name in the runtime directory, which is the first that is set of these.
	local function connect_pipewire()
		local name = env("PIPEWIRE_REMOTE") or "pipewire-0"
		if not path.is_abs(name) then
			local dir = env("PIPEWIRE_RUNTIME_DIR") or env("XDG_RUNTIME_DIR")
			if not dir then return nil, "no PipeWire server found: XDG_RUNTIME_DIR isn't set" end
			name = path.join(dir, name)
		end
		local connection = socket.connect(name, false, true)
		if not connection then return nil, "no PipeWire server found" end
		return connection
	end
	--: is_function(connect_pipewire, {}, { Optional(sockets.Socket), Optional(String) })

	local function connect_compositor()
		local name = env("WAYLAND_DISPLAY")
		if not name then return nil, "no Wayland compositor: WAYLAND_DISPLAY isn't set" end
		if not path.is_abs(name) then
			local dir = env("XDG_RUNTIME_DIR")
			if not dir then return nil, "no Wayland compositor: XDG_RUNTIME_DIR isn't set" end
			name = path.join(dir, name)
		end
		return socket.connect(name)
	end
	--: is_function(connect_compositor, {}, { Optional(sockets.Socket), Optional(String) })

	-- Whether GNOME's extension for that runs.
	local function pins_by_tags()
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
	--: is_function(pins_by_tags, {}, { Boolean })

	local desktops = desktops_of({ c = opts.c, memory = memory, socket = socket, getenv = env, files = { read_file = file.read_file, list = file.list, replace_file = file.replace_file, remove = file.remove }, is_alive = process.alive,
		now_ms = process.now_ms, bus = function() return open_bus("session") end, scripts = opts.root .. "/data", log = log })
	-- As popups.choose() has it.
	local popups_way = "by_desktop"
	local function attaches()
		local other = desktops.other()
		return popups_way == "part_of_window" or popups_way == "by_desktop" and other ~= nil and other.popups_over_windows
	end
	--: is_function(attaches, {}, { Boolean })

	local function problem_with_window(where)
		--: is(where, places.Where)
		local connection, err = connect_compositor()
		if not connection then return err or "no Wayland compositor" end
		return window.problem_with(connection, descriptor.close, pins_by_tags, where)
	end
	--: is_function(problem_with_window, { places.Where }, { Optional(String) })

	-- Its process starts with the first window.
	local wanted = opts.getenv("DRAWS_ON")
	local card, said = nil, function() end
	--: is(card, Optional(cards.Card)); is(said, Function({ String }, {}))
	local function card_of_all()
		local before = card
		if before then return before end
		local own = cards.new({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms, log = log, files = file,
			getenv = opts.getenv, told = function(why) said(why) end, kept_in = function()
				local directory = own_directory("cache")
				local inside = directory and path.join(directory, "shaders")
				return inside and file.make_private(inside) and inside or nil
			end })
		card = own
		if wanted then own:choose(wanted) end
		return own
	end
	--: is_function(card_of_all, {}, { cards.Card })


	-- Every connection that may still be open: one outlives its window while something that was copied there is on the clipboard.
	local connected = {} --: is(connected, List(connections_to.Connection))
	local function start_connection()
		local connection, err = connect_compositor()
		if not connection then return nil, err end
		local conn = connections_to(connection, descriptor.close)
		-- A window's poll reads its own socket; this is for the polls of other windows, and for a connection that has outlived its window.
		if connection.fd then socket.watch(connection.fd, function() conn:serve() end) end
		for i = #connected, 1, -1 do
			local one = connected[i]
			if one and one.dead then table.remove(connected, i) end
		end
		connected[#connected + 1] = conn
		return conn
	end
	--: is_function(start_connection, {}, { Optional(connections_to.Connection), Optional(String) })
	local function is_lending()
		local is_so = false
		for i = #connected, 1, -1 do
			local conn = connected[i]
			if conn and conn.dead then table.remove(connected, i) elseif conn and conn.lends and conn.is_wanted then is_so = true end
		end
		return is_so
	end
	--: is_function(is_lending, {}, { Boolean })
	local function open_once(conn, o, where, again)
		--: is(conn, connections_to.Connection); is(again, Boolean)
		--: is(o, windows.Options)
		--: is(where, Optional(places.Where))
		conn:await()
		local compose = compose_files({ locale = locale, read_file = read_file,
			getenv = variables("XCOMPOSEFILE XLOCALEDIR XDG_DATA_DIRS XDG_CONFIG_HOME HOME"),
			decompress = function(data) return (unpacker.decompress(data)) end, copy = opts.root .. "/data/x11-locale" })
		return window.open({
			app_id = opts.app_id, hyprland = desktops.hyprland(again), desktop = desktops.other(), attaches = attaches, reads_tags = pins_by_tags, conn = conn, descriptors = descriptor, memory = memory, now_ms = process.now_ms, log = log,
			glyphs = images_of_glyphs, card = card_of_all(),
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
						return connect_bus(ibus_address(vars, file.read_file, process.alive))
					end,
				}, callbacks)
			end,
		}, { title = o.title, width = o.width, height = o.height, min_width = o.min_width, min_height = o.min_height, size = o.size, fit = o.fit, session = o.session,
			touch = o.touch, bare = o.bare, floats = o.floats }, where)
	end
	--: is(open_once, lasting.Open)
	local function open_window(o, where)
		--: is(o, WindowOptions)
		--: is(where, Optional(places.Where))
		return lasting({ connect = start_connection, open = open_once, now_ms = process.now_ms, wait = socket.wait }, o, where)
	end

	local listen = listeners(opts.c, memory, socket, log)

	local start = locked({ start = lockeds({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, read_file = read_file, now_ms = process.now_ms }), wake = socket.wake,
		now_ms = process.now_ms, log = log })

	local output = sound.output({ connect = connect_sound, key = sound_key, watch = socket.watch, wake = socket.wake, now_ms = process.now_ms, memory = memory,
		log = log, name = opts.app_id, id = opts.app_id })

	local own_data = own_path("data")
	local media = media_of({ files = on_disk, memory = memory, root = opts.root, socket = { wake = socket.wake, wait = socket.wait }, start = start, now_ms = process.now_ms },
		opts.architecture, own_data and own_data .. "/libraries", { family_face = fonts.family_face, preferred_face = fonts.preferred_face, list = function(faces, more) return fonts.list(faces, more) end }, process.unix_time)

	local of_models = require("linux.models").new({ card = { c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms,
		log = log, files = file, getenv = opts.getenv, told = function(why) log("graphics card for models: " .. why) end, kept_in = function() return nil end },
		share = function(size) return descriptor.shared_memory("model", size) end, which = wanted or "none", preferred = function() return card_of_all():preferred() end, files = on_disk,
		reading = { start = start, memory = memory, root = opts.root, wake = socket.wake, now_ms = process.now_ms } })

	local sqlite = opts.sqlite
	local open_store = sqlite and keepers({ start = companion.start, memory = memory, library = sqlite, wake = socket.wake, files = on_disk,
		random = random, unix_time = process.unix_time, now_ms = process.now_ms, log = log })
		or function() return nil, "this app was started without SQLite" end
	local capacity = capacities({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms })
	local index = indexes({ keeping = opts.index_keeping, start = companion.start, wake = socket.wake, now_ms = process.now_ms, log = log })

	local place_of = index_places(on_disk)

	return {
		now_ms = process.now_ms,
		memory = memory,
		fonts = fonts,
		glyphs = images_of_glyphs,
		locale = locale,
		decode_png = images.decode,
		open_window = open_window,
		problem_with_window = problem_with_window,
		stands = desktops.stands,
		set_windows_hidden = desktops.set_hidden,
		windows = desktops.windows,
		replace_file = file.replace_file,
		open_store = open_store,
		clipboards = clipboards({ app_id = opts.app_id, desktop = desktops.other(), c = opts.c, memory = memory, socket = socket, connect_to = function(at) return socket.connect(at, false, true) end, getenv = env, read_file = file.read_file, list = file.list, log = log, connect = start_connection, pipes = descriptor, wake = socket.wake, now_ms = process.now_ms }),
		open_index = index.open,
		open_database = databases({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms, log = log }),
		libarchive = require("linux.archives")({ c = opts.c, memory = memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = process.now_ms, log = log }, env),
		place_of = place_of,
		popups = { choose = function(way)
			--: is(way, String)
			popups_way = way
		end },
		graphics = {
			list = function() return gpu_cards.list({ list = file.list, read_file = file.read_file }) end,
			draws = function() return card ~= nil and card:shares(nil, nil) end,
			choose = function(which, told)
				--: is(which, String); is(told, Function({ String }, {}))
				said = told
				if not wanted then
					card_of_all():choose(which)
					of_models.choose(which)
				end
			end,
		},
		staying = staying.new,
		sound = output,
		pdf = require("pdf.opening")({ start = start, files = on_disk, memory = memory, root = opts.root, wake = socket.wake, now_ms = process.now_ms, platform = "linux-" .. opts.architecture, folder = own_data and own_data .. "/libraries" }),
		read_fonts = require("font.reading").new({ start = start, files = on_disk, memory = memory, root = opts.root, wake = socket.wake, now_ms = process.now_ms }),
		font_folder = path.join(base("data"), "fonts"),
		open_film = media.open_film,
		problem_with_films = media.problem_with_films,
		open_picture = media.open_picture,
		read_picture = media.read_picture,
		write_pictures = media.write_pictures,
		read_model = of_models.read,
		limit_models = of_models.limit,
		model_card = of_models.drawing,
		languages = languages.shipped(opts.root .. "/data/languages", opts.root .. "/native/linux-" .. opts.architecture .. "/languages", ".so.gz"),
		last_commit = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			return require("repositories.git_commit")({ start = start, files = on_disk, memory = memory, root = opts.root, at = at, wake = socket.wake, now_ms = process.now_ms, log = log })
		end,
		colorer = function(list)
			--: is(list, Function({}, { List(languages.Language) }))
			return tree_colors({ files = on_disk, memory = memory, root = opts.root, start = start, wake = socket.wake, now_ms = process.now_ms, languages = list, log = log })
		end,
		play_film = players({ memory = memory, sound = output, wake = socket.wake, now_ms = process.now_ms }),
		listen = listen,
		wait = socket.wait,
		wake = socket.wake,
		addresses = function() return addresses(function(path) return (file.read_file(path)) end) end,
		web = servers.new({ listen = listen, wake = socket.wake, memory = memory, now_ms = process.now_ms, unix_time = process.unix_time, random = random, log = log }),
		bus = open_bus,
		network = networks({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms, unix_time = process.unix_time, read_file = function(path) return (file.read_file(path)) end, random = random, decoder = unpacker.decoder, tls = opts.tls }),
		files = on_disk,
		own_directory = own_directory,
		-- While it's held, a request to end the program waits.
		hold_ending = endings(opts.c).hold,
		own_path = own_path,
		home = home,
		trash = function(at)
			--: is(at, Function({ String }, { folder.Folder }))
			local clock = zone()
			return trash({ at = at, files = on_disk, home = home, data = base("data"), user = opts.c.getuid(), zone = clock and zones.read("here", clock) or zones.utc, unix_time = process.unix_time, later = function(run) socket.wake(run, process.now_ms()) end })
		end,
		hear_shade = function(told)
			--: is(told, Function({ Boolean }, {}))
			return desktop_shade(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		applications = function(folder_at)
			--: is(folder_at, Function({ String }, { folder.Folder }))
			local tools = { now_ms = process.now_ms, wake = socket.wake } --: is(tools, result_types.Tools)
			return require("applications.on_linux")({ tools = tools, spawn = require("linux.apart")(opts.c, memory, tools), getenv = opts.getenv, kind = file.kind, read_file = file.read_file, folder_at = folder_at })
		end,
		installed = {
			find_state = function(where)
				--: is(where, String)
				if where:find("\0", 1, true) then return "missing" end
				local kind = file.kind(where)
				if not kind then return "missing" end
				return kind == "file" and opts.c.access(where, opts.c.X_OK) and "runs" or "not_executable"
			end,
			list_folders = function()
				local out = {} --: is(out, List(String))
				for one in (opts.getenv("PATH") or ""):gmatch("[^:]+") do out[#out + 1] = one end
				return out
			end,
		},
		commands = function(wall)
			--: is(wall, Optional(String))
			-- Where distributions have programs and what they load (Filesystem Hierarchy Standard 3.0; /nix/store on NixOS).
			return require("linux.commands")({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms, environment = {}, shut_in = wall and { path = wall, reads = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } } or nil })
		end,
		-- By require, as this function has all the locals of those around it that LuaJIT lets it use.
		terminal_programs = function() return require("linux.terminal_programs")({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms, watch = require("linux.watching")({ c = opts.c, memory = memory, socket = socket }).process }) end,
		keys = function() return portal_keys({ now_ms = process.now_ms, wake = socket.wake }, open_bus("session").service("org.freedesktop.portal.Desktop"), opts.app_id) end,
		take_screens = function(told)
			--: is(told, Function({ Optional(Map(String, raster.Image)), Optional(String) }, {}))
			local conn, why = start_connection()
			if not conn then return told(nil, why) end
			require("wayland.screen_pictures").take({ conn = conn, shared_memory = function(size) return descriptor.shared_memory("screen", size) end, memory = memory }, told)
		end,
		is_lending = is_lending,
		capturing = function()
			return require("wayland.screen_pictures").capturing(start_connection, function(size) return descriptor.shared_memory("screen", size) end, memory)
		end,
		pick_color = function(told)
			--: is(told, Function({ Optional(Number), Optional(String) }, {}))
			require("screens.picked_color")(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		open_address = function(address, told)
			--: is(address, String); is(told, Function({ Optional(String) }, {}))
			require("screens.opened_address")(open_bus("session").service("org.freedesktop.portal.Desktop"), address, told)
		end,
		hear_stillness = function(told)
			--: is(told, Function({ Boolean }, {}))
			return desktop_stillness(open_bus("session").service("org.freedesktop.portal.Desktop"), told)
		end,
		zone = zone,
		small_looks = function(o)
			--: is(o, { staying = Optional(staying.Staying), most_bytes = Function({}, { Number }) })
			local own, why = own_directory("cache")
			if not own then return nil, why end
			return thumbnails.new({ files = on_disk, place_of = place_of, staying = o.staying, memory = memory, tools = { now_ms = process.now_ms, wake = socket.wake }, unix_time = process.unix_time, root = own .. "/thumbnails", own = own .. "/small looks",
				name = opts.app_id, most_bytes = o.most_bytes, log = log })
		end,
		power = capacity.power,
		room = capacity.room,
		most_followed = capacity.most_followed,
		sound_graph = require("sounds.pipewire_graph")({ connect = connect_pipewire, watch = socket.watch, memory = memory, close = function(fd) opts.c.close(fd) end, tools = { now_ms = process.now_ms, wake = socket.wake },
			name = opts.app_id, listen = require("sounds.pulse_levels").levels({ connect = connect_sound, key = sound_key, watch = socket.watch, memory = memory, name = opts.app_id, id = opts.app_id }) }),
		drives = require("linux.drives")({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms, bus = function() return open_bus("system") end }),
		process_rows = require("linux.running_rows")({ c = opts.c, memory = memory, socket = socket, now_ms = process.now_ms, root = opts.root }),
		build_page = function(to)
			--: is(to, String)
			return companion.start("everything/page_start.lua", { to })
		end,
		saving = function() return saving({ start = companion.start, files = on_disk, memory = memory, wait = socket.wait, log = log }) end,
		disk_folders = function(is_low, met)
			--: is(is_low, Optional(Boolean)); is(met, Optional(Function({ String, on_disk_files.Status }, {})))
			return watched_folders({ c = opts.c, memory = memory, socket = socket }, companion.start, process.now_ms, is_low, met)
		end,
		only_one = only_one(opts.c, memory, socket, log),
		answering = require("linux.answering").answering(opts.c, memory, socket, log),
		random = random,
		launch_token = function() return env("XDG_ACTIVATION_TOKEN") end,
		passing = function(directory) return passing.new({ files = on_disk, unix_time = process.unix_time, directory = directory }) end,
		unix_time = process.unix_time,
		accessibility_bus = accessibility_bus,
	}
end
