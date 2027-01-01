-- The fonts of the system, by way of fontconfig's settings.
--
--   fonts(options) -> text.fonts' Fonts; options:
--     c, memory, hb: as in linux.system, hb as HarfBuzz' library. locale: such as "ja_JP.UTF-8"
--     getenv: only for the variables that fontconfig reads. kept_in: the file for what is known of the fonts, or nil: each start reads them all
local c_harfbuzz = require("c.harfbuzz")
local files_of = require("linux.files")
local font_file = require("text.font_file")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local libc = require("c.libc")
local memories = require("bind.memory")
local system_fonts = require("text.system_fonts")

--: Options = { c = libc.Library, hb = c_harfbuzz.Library, memory = memories.Memory, locale = String, getenv = Function({ String }, { Optional(String) }), kept_in = Optional(String), log = Function({ String }, {}) }
--: extends(files_of.File, font_file.FontFile)

return function(opts)
	--: is(opts, Options)
	local memory, log, kept_in = opts.memory, opts.log, opts.kept_in
	local file, hb = files_of(opts.c, memory), harfbuzz(opts.hb, memory)

	local function open_font(p)
		--: is(p, String)
		--: returns(Optional(font_file.FontFile), Optional(String))
		local font, err = file.open_file_for_reading(p)
		if not font then return nil, err end
		return font
	end

	local config, config_error = fontconfig.load_configuration({ cwd = (file.get_working_directory()), default_directory = "/etc/fonts",
		getenv = opts.getenv,
		files = { read_file = file.read_file, find_file_type = file.find_file_type, is_link = file.is_link, list_directory = file.list_directory,
			realpath = file.realpath } })
	local fonts_of_system = nil
	if config then
		fonts_of_system = system_fonts({ harfbuzz = hb, memory = memory, config = config,
			files = { list_directory = file.list_directory, find_file_type = file.find_file_type, stat = file.stat, realpath = file.realpath,
				open_file_for_reading = function(p) return (open_font(p)) end },
			cache = kept_in and {
				read_cache = function() return (file.read_file(kept_in)) end,
				write_cache = function(text)
					local ok, err = file.replace_file_without_sync(kept_in, text)
					if not ok then log("cannot keep the font cache: " .. tostring(err)) end
				end,
			} })
	else
		log("no system fonts: " .. tostring(config_error))
	end
	return fonts({ harfbuzz = hb, files = { open_file_for_reading = open_font }, locale = opts.locale, system_fonts = fonts_of_system, home_folder_path = opts.getenv("HOME") })
end
