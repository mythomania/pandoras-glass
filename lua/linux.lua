-- Everything the library uses of the system, for Linux: the one file that
-- takes the FFI, files, environment, processes, sockets, clock and native
-- libraries from LuaJIT, and hands each part what it uses. Whoever holds what
-- it returns holds what that gives, and nothing else here gives any. It is
-- outside (sandbox.lua): the file that starts a program installs the library's
-- modules, loads this file with dofile, and hands the program what it needs.
--
--   open(opts) -> sys; opts:
--     root: the directory that holds native/ and data/
--     app_id: the program's id, for the compositor and input methods
--     shm_name: names the windows' shared memory in /proc/<pid>/fd
--     font_cache: a file to keep what is known of the system's fonts in, or
--       nil for none: each start then reads them all when it first needs them
--     log(message): told of what goes wrong without stopping anything
--   sys:
--     now_ms(): a monotonic clock, milliseconds
--     fonts: text.fonts; fonts.face maps any file it is given the path of
--     glyphs: text.glyphs, for draw.list's replay
--     decode_png(data) -> { px, w, h }, or nil and why (draw.png)
--     open_window(opts) -> window.window, or nil and why; opts: { title,
--       width, height, min_width, min_height } (logical pixels)
local ffi = require("ffi")

local compose_files = require("input.compose_files")
local cursor_theme = require("window.cursor_theme")
local dbus = require("input.dbus")
local descriptors = require("system.descriptors")
local files = require("system.files")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local glyphs = require("text.glyphs")
local harfbuzz = require("system.harfbuzz")
local ibus_address = require("input.ibus_address")
local input_method = require("input.input_method")
local keyboard = require("input.keyboard")
local memory = require("system.memory")
local outline = require("text.outline")
local paint = require("text.paint")
local path = require("system.path")
local png = require("draw.png")
local process = require("system.process")
local sockets = require("system.sockets")
local system_fonts = require("text.system_fonts")
local window = require("window.window")
local zlib = require("system.zlib")

-- Bytes of glyph images kept: several screens of text at high density.
local GLYPH_BYTES = 32 * 1024 * 1024
-- How long an input method's bus may take to answer (ms); the window waits.
local BUS_MS = 250

return function(opts)
	local getenv, log = os.getenv, opts.log
	local arch = assert(({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch], "no native libraries for " .. jit.arch)
	local function native(name) return ffi.load(opts.root .. "/native/linux-" .. arch .. "/" .. name) end

	local mem, proc, file = memory(ffi), process(ffi), files(ffi)
	local socket = sockets(ffi, log)
	local descriptor = descriptors(ffi, socket.watch)
	local inflate = zlib(ffi, native("libz.so"))
	local hb = harfbuzz(ffi, native("libharfbuzz.so"), jit.off)
	local images = png(mem, inflate)
	local outlines = outline(mem)

	local function env(name)
		local v = getenv(name)
		return v ~= "" and v or nil
	end
	-- os.getenv for the variables names (separated by spaces) alone.
	local function variables(names)
		local allowed = {}
		for name in names:gmatch("%S+") do allowed[name] = true end
		return function(name)
			assert(allowed[name], name)
			return getenv(name)
		end
	end
	-- The locale of characters and the language of the text shown.
	local locale = env("LC_ALL") or env("LC_CTYPE") or env("LANG") or "C"

	local config, config_error = fontconfig.load({ cwd = file.cwd(), default_path = "/etc/fonts",
		getenv = variables("FONTCONFIG_FILE FONTCONFIG_PATH HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS"),
		files = { read_file = file.read_file, kind = file.kind, is_link = file.is_link, list = file.list,
			realpath = file.realpath } })
	if not config then log("no system fonts: " .. config_error) end
	local font_files = { list = file.list, kind = file.kind, stat = file.stat, realpath = file.realpath, open = file.open }
	local cache = opts.font_cache and {
		read = function() return (file.read_file(opts.font_cache)) end,
		write = function(text)
			local ok, err = file.replace_file(opts.font_cache, text)
			if not ok then log("cannot keep the font cache: " .. err) end
		end,
	}

	local function open_window(o)
		local name = env("WAYLAND_DISPLAY")
		if not name then return nil, "no Wayland compositor: WAYLAND_DISPLAY isn't set" end
		if not path.is_abs(name) then
			local dir = env("XDG_RUNTIME_DIR")
			if not dir then return nil, "no Wayland compositor: XDG_RUNTIME_DIR isn't set" end
			name = path.join(dir, name)
		end
		local connection, err = socket.connect(name)
		if not connection then return nil, err end
		local compose = compose_files({ locale = locale, read_file = file.read_file,
			getenv = variables("XCOMPOSEFILE XLOCALEDIR XDG_DATA_DIRS XDG_CONFIG_HOME HOME"),
			decompress = inflate.decompress, copy = opts.root .. "/data/x11-locale" })
		local bus = dbus({ connect = socket.connect, watch = socket.watch, uid = proc.uid(), now_ms = proc.now_ms,
			memory = mem })
		local function connect_bus(address) return address and (bus.connect(address, BUS_MS)) end
		return window.open({
			socket = connection, descriptors = descriptor, copy = mem.copy, now_ms = proc.now_ms, log = log,
			read_keymap = function(text)
				return keyboard.from_text(text, function()
					local t, why = compose.load()
					if not t then log("no Compose sequences: " .. why) end
					return t
				end)
			end,
			cursor_image = cursor_theme.new(
				variables("XCURSOR_THEME XCURSOR_SIZE XCURSOR_PATH HOME XDG_DATA_HOME XDG_DATA_DIRS"), file.read_file),
			input_method = function(callbacks)
				return input_method.new({
					program = opts.app_id, now_ms = proc.now_ms,
					session_bus = function() return connect_bus(env("DBUS_SESSION_BUS_ADDRESS")) end,
					ibus = function()
						local vars = variables("IBUS_ADDRESS IBUS_ADDRESS_FILE WAYLAND_DISPLAY XDG_CONFIG_HOME HOME")
						return connect_bus(ibus_address(vars, file.read_file, proc.alive))
					end,
				}, callbacks)
			end,
		}, { title = o.title, width = o.width, height = o.height, min_width = o.min_width, min_height = o.min_height,
			app_id = opts.app_id, shm_name = opts.shm_name })
	end

	return {
		now_ms = proc.now_ms,
		fonts = fonts({ hb = hb, map_file = file.map_file, locale = locale,
			system = config and system_fonts({ hb = hb, memory = mem, files = font_files, config = config, cache = cache }) }),
		glyphs = glyphs(outlines, paint(mem, outlines, images), GLYPH_BYTES),
		decode_png = images.decode,
		open_window = open_window,
	}
end
