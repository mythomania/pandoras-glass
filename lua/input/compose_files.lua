-- Finds the user's Compose file in the same places as libxkbcommon: $XCOMPOSEFILE, $XDG_CONFIG_HOME/XCompose (or ~/.config/XCompose),
-- ~/.XCompose, and then the file of the locale, which compose.dir in the X locale folder names.
--
-- libxkbcommon's X locale folder is $XLOCALEDIR, or one that was set when it was built. Without $XLOCALEDIR, this module takes the first of
-- these folders that contains a compose.dir: X11/locale in each folder of $XDG_DATA_DIRS, /usr/share/X11/locale and
-- /usr/local/share/X11/locale. If there is none, it takes the bundled locale data of libX11, which lua/input/from_libx11.lua makes.
local compose = require("input.compose")

-- In bytes. The largest file of libX11 has less than 1 MB.
local MAX_FILE_SIZE = 2 ^ 24

-- locale_name: A POSIX locale name.
-- decompress(data, max_byte_count): Decompresses gzip, or returns nil.
-- bundled_locale_folder: Made by lua/input/from_libx11.lua.
--: ComposeFileOptions = {
--:   get_environment_variable = Function({ String }, { Optional(String) }), read_file = Function({ String }, { Optional(String) }),
--:   locale_name = String, decompress = Function({ String, Number }, { Optional(String) }), bundled_locale_folder = String,
--: }
--: is_data_type(ComposeFileOptions)

local M = {}

-- Returns nil and an error message if there is no Compose file for the locale, or if the first one found is invalid.
function M.load_compose_table(options)
	--: is(options, ComposeFileOptions)
	--: returns(Optional(compose.ComposeTable), Optional(String))
	local read_file = options.read_file

	local function get_nonempty_environment_variable(name)
		local variable_value = options.get_environment_variable(name)
		return variable_value ~= "" and variable_value or nil
	end

	local function create_locale_data_source(folder)
		--: is(folder, String)
		--: returns(compose.LocaleDataSource)
		return { locale_folder = folder, read_locale_file = function(name) return (read_file(folder .. "/" .. name)) end }
	end

	local function find_system_locale_folder()
		local folder = get_nonempty_environment_variable("XLOCALEDIR")
		if folder then return folder end
		local candidate_folders = {}
		for data_folder in (get_nonempty_environment_variable("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"):gmatch("[^:]+") do
			candidate_folders[#candidate_folders + 1] = data_folder .. "/X11/locale"
		end
		candidate_folders[#candidate_folders + 1] = "/usr/share/X11/locale"
		candidate_folders[#candidate_folders + 1] = "/usr/local/share/X11/locale"
		for _, candidate_folder in ipairs(candidate_folders) do
			if read_file(candidate_folder .. "/compose.dir") then return candidate_folder end
		end
		return nil
	end

	local function create_bundled_locale_data_source()
		--: returns(compose.LocaleDataSource)
		local file_names_by_locale_folder = {}
		for locale_folder_name, file_number in (read_file(options.bundled_locale_folder .. "/index") or ""):gmatch("(%S+) (%d+)") do file_names_by_locale_folder[locale_folder_name] = file_number end
		return {
			locale_folder = options.bundled_locale_folder,
			read_locale_file = function(name)
				local locale_folder_name = name:match("^([^/]+)/Compose$")
				local file_name = name
				if locale_folder_name then file_name = file_names_by_locale_folder[locale_folder_name] end
				local compressed_data = file_name and read_file(options.bundled_locale_folder .. "/" .. file_name .. ".gz")
				return compressed_data and (options.decompress(compressed_data, MAX_FILE_SIZE))
			end,
		}
	end

	local system_folder = find_system_locale_folder()
	local locale_data = system_folder and create_locale_data_source(system_folder) or create_bundled_locale_data_source()
	-- The bundled files are compressed, and have other names than their paths say.
	local function read_compose_file(path)
		--: is(path, String)
		local prefix = locale_data.locale_folder .. "/"
		if path:sub(1, #prefix) == prefix then return locale_data.read_locale_file(path:sub(#prefix + 1)) end
		return (read_file(path))
	end
	local home_folder, configuration_folder = get_nonempty_environment_variable("HOME"), get_nonempty_environment_variable("XDG_CONFIG_HOME")
	local candidate_paths = {}
	candidate_paths[#candidate_paths + 1] = get_nonempty_environment_variable("XCOMPOSEFILE")
	if configuration_folder and configuration_folder:sub(1, 1) == "/" then
		candidate_paths[#candidate_paths + 1] = configuration_folder .. "/XCompose"
	elseif home_folder then
		candidate_paths[#candidate_paths + 1] = home_folder .. "/.config/XCompose"
	end
	if home_folder then candidate_paths[#candidate_paths + 1] = home_folder .. "/.XCompose" end
	candidate_paths[#candidate_paths + 1] = compose.find_locale_compose_file(locale_data, options.locale_name)
	for _, path in ipairs(candidate_paths) do
		local file_text = read_compose_file(path)
		if file_text then
			local compose_table, error_message = compose.parse_compose_file(file_text, { locale_name = options.locale_name, locale_data = locale_data, home_folder = home_folder, read_file = read_compose_file })
			if error_message then return nil, path .. ": " .. error_message end
			return compose_table
		end
	end
	return nil, "no Compose file for locale " .. options.locale_name
end

return M
