-- The person's Compose table, from the files libxkbcommon finds:
-- $XCOMPOSEFILE, $XDG_CONFIG_HOME/XCompose (or ~/.config/XCompose),
-- ~/.XCompose, then the locale's file from the X locale directory's
-- compose.dir after locale.alias. libxkbcommon's X locale directory is
-- $XLOCALEDIR or one fixed at build time; here, without $XLOCALEDIR, it is
-- the first of each $XDG_DATA_DIRS entry's X11/locale (the default
-- /usr/local/share and /usr/share), /usr/share/X11/locale and
-- /usr/local/share/X11/locale that has a compose.dir. Without one, a copy
-- of libX11's X locale data takes its place, with the same name resolution;
-- %L and %S in a user file's includes name whichever is in use.
--
--   compose_files(opts) -> { load() -> input.compose table, or nil and why }
--     opts:
--       getenv(name), read_file(path) -> text or nil
--       locale: a POSIX locale name
--       decompress(data, max_size) -> text, or nil (gzip)
--       copy: the directory of the copy (made by lua/input/from_libx11.lua):
--         compose.dir.gz, locale.alias.gz, each distinct Compose file once as
--         <n>.gz, and index ("<dir> <n>" lines)
local compose = require("input.compose")

-- The largest file that libX11 ships has less than 1 MB.
local MAX_FILE_SIZE = 2 ^ 24

--: ComposeFileOptions = { getenv = Function({ String }, { Optional(String) }), read_file = Function({ String }, { Optional(String) }), locale = String, decompress = Function({ String, Number }, { Optional(String) }), bundled_folder = String }

local M = {}

function M.load_compose_table(opts)
	--: is(opts, ComposeFileOptions)
	--: returns(Optional(compose.ComposeTable), Optional(String))
	local read_file = opts.read_file

	local function getenv(name)
		local v = opts.getenv(name)
		return v ~= "" and v or nil
	end

	local function directory_source(dir)
		--: is(dir, String)
		--: returns(compose.LocaleDataSource)
		return { root = dir, read = function(name) return (read_file(dir .. "/" .. name)) end }
	end

	-- The system's X locale directory, or nil.
	local function system_directory()
		local dir = getenv("XLOCALEDIR")
		if dir then return dir end
		local candidates = {}
		for d in (getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"):gmatch("[^:]+") do
			candidates[#candidates + 1] = d .. "/X11/locale"
		end
		candidates[#candidates + 1] = "/usr/share/X11/locale"
		candidates[#candidates + 1] = "/usr/local/share/X11/locale"
		for _, d in ipairs(candidates) do
			if read_file(d .. "/compose.dir") then return d end
		end
		return nil
	end

	local function copy_source()
		--: returns(compose.LocaleDataSource)
		local index = {}
		for dir, n in (read_file(opts.bundled_folder .. "/index") or ""):gmatch("(%S+) (%d+)") do index[dir] = n end
		return {
			root = opts.bundled_folder,
			read = function(name)
				local dir = name:match("^([^/]+)/Compose$")
				local file = name
				if dir then file = index[dir] end
				local data = file and read_file(opts.bundled_folder .. "/" .. file .. ".gz")
				return data and (opts.decompress(data, MAX_FILE_SIZE))
			end,
		}
	end

	do
		local dir = system_directory()
		local source = dir and directory_source(dir) or copy_source()
		-- Through the source for a path under its root.
		local function read(file)
			--: is(file, String)
			local prefix = source.root .. "/"
			if file:sub(1, #prefix) == prefix then return source.read(file:sub(#prefix + 1)) end
			return (read_file(file))
		end
		local home, config = getenv("HOME"), getenv("XDG_CONFIG_HOME")
		local files = {}
		files[#files + 1] = getenv("XCOMPOSEFILE")
		if config and config:sub(1, 1) == "/" then
			files[#files + 1] = config .. "/XCompose"
		elseif home then
			files[#files + 1] = home .. "/.config/XCompose"
		end
		if home then files[#files + 1] = home .. "/.XCompose" end
		files[#files + 1] = compose.find_locale_compose_file(source, opts.locale)
		for _, file in ipairs(files) do
			local text = read(file)
			if text then
				local t, err = compose.parse_compose_file(text, { locale = opts.locale, source = source, home = home, read = read })
				if err then return nil, file .. ": " .. err end
				return t
			end
		end
		return nil, "no Compose file for locale " .. opts.locale
	end

end

return M
