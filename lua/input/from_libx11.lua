-- Writes data/x11-locale/, the X locale data input.compose_files falls back to when the system has no X locale directory, from libX11's
-- sources (data/built_from_source/sources.txt pins the release, which is fetched):
--
--   bin/luajit lua/input/from_libx11.lua [OUT-FOLDER]
--
-- Needs: curl, tar with xz. The files are made as libX11's nls/Makefile makes them: each .pre file through the C preprocessor (WCHAR32=1) and
-- cpprules.in's CPP_SED_MAGIC; compose.dir and locale.alias then get the extra "name: value" lines of nls/Makefile.am. The installed X locale
-- directory's path (X11_LOCALEDATADIR, used by include statements) becomes %S, which the reader expands to the directory in use.
--
-- Files are bytes here (locale.alias is not all UTF-8), as in libX11's build with LC_CTYPE=C. Output, each file gzip-compressed:
--   compose.dir.gz, locale.alias.gz
--   <n>.gz: each distinct Compose file once
--   index: lines "<locale directory> <n>", the Compose file of each locale directory
-- Only the Compose files UTF-8 locales use are kept: those compose.dir names for a locale whose codeset is UTF-8, and the files they include. The
-- reader sends every other codeset to its locale's UTF-8 variant, and the rest of libX11's files are in legacy encodings it cannot read.
local root = arg[0]:match("^(.*)lua/input/[^/]*$")
root = root == "" and "." or root:sub(1, -2)
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
local programs = dofile(root .. "/lua/script_host.lua")(root, modules)
local sources = modules.load_file(root .. "/lua/built_from_source/pinned_downloads.lua")()(programs)
local gzip = modules.require("deflate")(programs.memory).gzip
local out = (arg[1] or root .. "/data/x11-locale") .. "/"
-- The folder of the release that has these files, once it's there
local source

-- What the C preprocessor leaves of these files, which only use comments in lines of their own and conditions without nesting. Anything else is
-- an error, since it would come out wrong. bind.preprocess is no help: it gives the tokens of C, and here the text between them counts.
local DEFINED = { WCHAR32 = true }
local function condition(line)
	local name = line:match("^#ifdef%s+([%w_]+)%s*$")
	if name then return DEFINED[name] or false end
	local all = true
	local rest = line:gsub("defined%(([%w_]+)%)", function(one)
		all = all and DEFINED[one] or false
		return "1"
	end)
	if rest:gsub("%s*&&%s*1", ""):find("^#if%s+1%s*$") then return all end
	return nil
end
local function preprocessed(path)
	local lines, is_comment, is_open, is_left_out = {}, false, false, false
	for line in assert(io.open(path, "rb")):lines() do
		local function check(is_fine) if not is_fine then error(path .. ": this isn't read here: " .. line, 0) end end
		if is_comment or line:find("^%s*/%*") then
			local rest = line:match("%*/(.*)$")
			check(not rest or not rest:find("%S"))
			is_comment = not rest
		elseif line:find("^#") then
			if line:find("^#endif") then
				check(is_open)
				is_open, is_left_out = false, false
			else
				local holds = condition(line)
				check(holds ~= nil and not is_open)
				is_open, is_left_out = true, not holds
			end
		elseif not is_left_out then
			check(not line:find("/*", 1, true) and not line:find("\\$") and not line:find("WCHAR32") and not line:find("__%u"))
			lines[#lines + 1] = line
		end
	end
	if is_comment or is_open then error(path .. ": a comment or a condition doesn't end", 0) end
	return lines
end

-- CPP_SED_MAGIC of cpprules.in.
local function without_marks(line)
	if line:find("^[\t ]*XCOMM$") or line:find("^[\t ]*XCOMM[^%w_]") then line = line:gsub("XCOMM", "#", 1) end
	if line:find("^[\t ]*XHASH") then line = line:gsub("XHASH", "#", 1) end
	return (line:gsub("X11_LOCALEDATADIR", "%%S"):gsub("@@$", "\\"))
end

local function made(name)
	local lines = {}
	for _, line in ipairs(preprocessed(source .. name)) do
		if line ~= "" then lines[#lines + 1] = without_marks(line) end
	end
	return lines
end
local function joined(lines) return #lines > 0 and table.concat(lines, "\n") .. "\n" or "" end

-- compose.dir and locale.alias: the "name: value" lines without the colon, before the whole file (nls/Makefile.am).
local function name_value_file(name)
	local all, plain = made(name), {}
	for _, line in ipairs(all) do
		if line:find("^[^#][^\t ]*:") then line = line:gsub(":", "", 1) end
		if not line:find("^[^#].*[\t ].*:") then plain[#plain + 1] = line end
	end
	return joined(plain) .. joined(all)
end

local bytes = 0
local function write(name, data)
	local file = assert(io.open(out .. name, "wb"))
	file:write(data)
	file:close()
	bytes = bytes + #data
end

local function write_all()
	local compose_dir = name_value_file("compose.dir.pre")
	write("compose.dir.gz", gzip(compose_dir))
	write("locale.alias.gz", gzip(name_value_file("locale.alias.pre")))

	local texts, directories = {}, {}
	local function take(directory)
		if texts[directory] then return end
		texts[directory] = joined(made(directory .. "/Compose.pre"))
		directories[#directories + 1] = directory
		for included in ("\n" .. texts[directory]):gmatch('\ninclude "%%S/([^/"]+)/Compose"') do take(included) end
	end
	for line in compose_dir:gmatch("[^\n]+") do
		local directory, locale = line:match("^([^#%s][^%s:]*)/Compose:?%s+(%S+)")
		local codeset = locale and locale:match("%.([^@]*)")
		if codeset and codeset:lower():gsub("[^%l%d]", "") == "utf8" then take(directory) end
	end
	table.sort(directories)

	local numbers, count, index = {}, 0, {}
	for i, directory in ipairs(directories) do
		local text = texts[directory]
		if not numbers[text] then
			count = count + 1
			numbers[text] = count
			write(count .. ".gz", gzip(text))
		end
		index[i] = directory .. " " .. numbers[text] .. "\n"
	end
	write("index", table.concat(index))
	-- What an earlier release had more of.
	local more = count + 1
	while os.remove(out .. more .. ".gz") do more = more + 1 end
	print(out, #directories .. " locale directories, " .. count .. " distinct Compose files, " .. bytes .. " bytes")
end

programs.run_main_and_exit("from_libx11.lua", function()
	programs.make_dirs(assert(programs.files.path_from_native_path(out)))
	programs.with_temporary_folder(function(work)
		source = sources.fetch("libx11", work) .. "/nls/"
		write_all()
	end)
end)
