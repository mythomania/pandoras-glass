-- Opens and writes pictures in a process that worker_process.lua started, as linux.system does in the program. The processes that this needs end with that one.
--
--   companion_pictures(system, how) -> image.conversion_worker's CompanionPictures. how: its CompanionPlaces. system: as linux.system has it. The fonts are only looked for when a drawing has letters
local c_harfbuzz = require("c.harfbuzz")
local companions = require("image.conversion_worker")
local fonts = require("text.fonts")
local fonts_of = require("linux.fonts")
local files_of = require("linux.files")
local libc = require("c.libc")
local linux_companions = require("linux.worker_process")
local locked = require("sandboxed_process.process")
local lockeds = require("linux.sandboxed_process")
local media_of = require("linux.media")
local memories = require("bind.memory")
local sockets = require("linux.sockets")

--: CompanionSystem = { c = libc.Library, own_harfbuzz = c_harfbuzz.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }), seconds_since_1970 = Function({}, { Number }) }
--: extends(CompanionSystem, linux_companions.Options)

return function(system, how)
	--: is(system, CompanionSystem); is(how, companions.ConversionWorkerSettings)
	--: returns(companions.ConversionWorkerImages)
	local file, socket = files_of(system.c, system.memory), system.socket
	-- What goes wrong with one picture is said where it's asked for.
	local function log(_) end
	local all_fonts = nil --: is(all_fonts, Optional(fonts.Fonts))
	local function its_fonts()
		--: returns(fonts.Fonts)
		local known = all_fonts
		if known then return known end
		local new = fonts_of({ c = system.c, hb = system.own_harfbuzz, memory = system.memory, locale = how.system_locale, kept_in = how.known_fonts_file, log = log, getenv = function(name) return how.font_variables[name] end })
		all_fonts = new
		return new
	end
	local start = locked({ start_process = lockeds({ c = system.c, memory = system.memory, architecture = system.architecture, root = system.root, socket = socket, read_file = function(path) return (file.read_file(path)) end, now_ms = system.now_ms }),
		schedule = socket.schedule, now_ms = system.now_ms, log = log })
	local media = media_of({ files = file.get_file_system(), memory = system.memory, root = system.root, event_loop = { schedule = socket.schedule, wait = socket.wait_for_events }, start_process = start, now_ms = system.now_ms }, system.architecture, how.libraries_folder, {
		family_face = function(name, weight, choice) return its_fonts().load_family_face(name, weight, choice) end, preferred_face = function(names, weight, choice) return its_fonts().load_preferred_face(names, weight, choice) end, list = function(faces, more) return its_fonts().create_font_list(faces, more) end }, system.seconds_since_1970)
	return { open_worker_image = function(from, told) return media.open_picture(from, told, nil) end, worker_image_encoder = media.write_pictures }
end
