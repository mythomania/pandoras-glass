-- The fonts of the system (text.fonts), chosen according to fontconfig's configuration.
local c_harfbuzz = require("c.harfbuzz")
local font_file = require("text.font_file")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local system_fonts = require("text.system_fonts")

-- getenv: Called for HOME and the variables that fontconfig reads.
-- cache_file_path: Of the file with the properties of the installed fonts. nil: each start reads all font files.
--: SystemFontDependencies = { c = libc.Library, harfbuzz_library = c_harfbuzz.Library, memory = memories.Memory, locale = String, getenv = Function({ String }, { Optional(String) }), cache_file_path = Optional(String), log = Function({ String }, {}) }
--: is_data_type(SystemFontDependencies)
--: extends(linux_files.File, font_file.FontFile)

local M = {}

-- Without a readable configuration, logs the error and returns Fonts without system fonts.
function M.open_system_fonts(dependencies)
	--: is(dependencies, SystemFontDependencies)
	--: returns(fonts.Fonts)
	local memory, log, cache_file_path = dependencies.memory, dependencies.log, dependencies.cache_file_path
	local files, harfbuzz_functions = linux_files(dependencies.c, memory), harfbuzz(dependencies.harfbuzz_library, memory)

	local function open_font_file(path)
		--: is(path, String)
		--: returns(Optional(font_file.FontFile), Optional(String))
		local opened_file, error_message = files.open_file_for_reading(path)
		if not opened_file then return nil, error_message end
		return opened_file
	end

	local configuration, configuration_error = fontconfig.load_configuration({ cwd = (files.get_working_directory()), default_directory = "/etc/fonts",
		getenv = dependencies.getenv,
		files = { read_file = files.read_file, find_file_type = files.find_file_type, is_link = files.is_link, list_directory = files.list_directory,
			realpath = files.realpath } })
	local configured_fonts = nil
	if configuration then
		configured_fonts = system_fonts({ harfbuzz = harfbuzz_functions, memory = memory, config = configuration,
			files = { list_directory = files.list_directory, find_file_type = files.find_file_type, stat = files.stat, realpath = files.realpath,
				open_file_for_reading = function(path) return (open_font_file(path)) end },
			cache = cache_file_path and {
				read_cache = function() return (files.read_file(cache_file_path)) end,
				write_cache = function(text)
					local is_written, error_message = files.replace_file_without_sync(cache_file_path, text)
					if not is_written then log("cannot keep the font cache: " .. tostring(error_message)) end
				end,
			} })
	else
		log("no system fonts: " .. tostring(configuration_error))
	end
	return fonts({ harfbuzz = harfbuzz_functions, files = { open_file_for_reading = open_font_file }, locale = dependencies.locale, system_fonts = configured_fonts, home_folder_path = dependencies.getenv("HOME") })
end

return M
