-- Converts pictures for the program in a process of its own, at the lowest priority.
--
--   converting_companion.words(quality, how) -> what such a process is started with, after what worker_process.lua gives it. quality: of a JPEG that isn't made from one (1 to 100), or nil. how: a CompanionPlaces
--   converting_companion.run(sys, open, words): returns when the program is gone or has closed the connection. sys: worker_process.lua's Inside. open(how) -> CompanionPictures: what opens and writes pictures there (linux.worker_images)
--   CompanionPlaces: libraries_folder: where libraries that were fetched are, or nil. known_fonts_file: the file for what is known of the system's fonts, or nil. font_variables: of the program's environment, those that fontconfig reads
local apart = require("image.conversion_process")
local worker_processes = require("worker_process")
local converting_here = require("image.in_process_converter")
local pictures = require("image.image")
local sources = require("video.video_source")
local writing = require("image.image_encoder")

local M = {}

--: CompanionPlaces = { libraries_folder = Optional(String), known_fonts_file = Optional(String), system_locale = String, font_variables = Map(String, String) }
--: CompanionPictures = { companion_open_picture = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), companion_writing = writing.Writing }

function M.create_worker_arguments(quality, how)
	--: is(quality, Optional(Number)); is(how, CompanionPlaces)
	--: returns(List(String))
	local words, names = { quality and ("%.0f"):format(quality) or "", how.libraries_folder or "", how.known_fonts_file or "", how.system_locale }, {} --: is(words, List(String)); is(names, List(String))
	for name in pairs(how.font_variables) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do words[#words + 1] = name .. "=" .. (how.font_variables[name] or "") end
	return words
end

function M.run(sys, open, words)
	--: is(sys, worker_processes.WorkerContext); is(open, Function({ CompanionPlaces }, { CompanionPictures })); is(words, List(String))
	--: returns()
	sys.lower_priority()
	local variables = {} --: is(variables, Map(String, String))
	for i = 5, #words do
		local name, value = (words[i] or ""):match("^([^=]+)=(.*)$")
		if name and value then variables[name] = value end
	end
	local folder, fonts_in, quality = words[2], words[3], tonumber(words[1] or "")
	local own = open({ libraries_folder = folder ~= "" and folder or nil, known_fonts_file = fonts_in ~= "" and fonts_in or nil, system_locale = words[4] or "C", font_variables = variables })
	local is_over = apart.serve(sys.parent_stream, converting_here({ image_files = sys.files, memory = sys.memory, now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, open_to_convert = own.companion_open_picture, image_writing = own.companion_writing, new_jpeg_quality = function() return quality end }))
	while not is_over() do sys.wait(-1) end
end

return M
