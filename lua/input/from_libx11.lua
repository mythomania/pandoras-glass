-- Writes data/x11-locale, the X locale data that input.compose_files uses if the system has no X locale folder, from the sources of libX11.
-- Downloads the release that data/built_from_source/sources.txt pins:
--
--   bin/luajit lua/input/from_libx11.lua [OUTPUT-FOLDER]
--
-- Needs curl, and tar with xz. Makes the files like nls/Makefile in libX11: runs each .pre file through the C preprocessor with WCHAR32=1,
-- and through CPP_SED_MAGIC in cpprules.in. Then adds the "name: value" lines of nls/Makefile.am to compose.dir and locale.alias.
-- X11_LOCALEDATADIR, the path of the installed X locale folder in include lines, becomes %S, which input.compose replaces by the folder in
-- use.
--
-- Handles the files as bytes, since locale.alias isn't completely UTF-8. The output, where each file but index is compressed with gzip:
--   compose.dir.gz, locale.alias.gz
--   <n>.gz: The distinct Compose files.
--   index: Lines "<locale folder> <n>".
-- Only contains the Compose files for UTF-8 locales in compose.dir, and the files that these include. input.compose uses UTF-8 variants for
-- locales with other codesets, since it can't read files in legacy encodings.
local root = arg[0]:match("^(.*)lua/input/[^/]*$")
root = root == "" and "." or root:sub(1, -2)
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
local programs = dofile(root .. "/lua/script_host.lua")(root, modules)
local sources = modules.load_file(root .. "/lua/built_from_source/pinned_downloads.lua")()(programs)
local gzip = modules.require("deflate")(programs.memory).gzip
local output_folder = (arg[1] or root .. "/data/x11-locale") .. "/"
-- Set after the download.
local nls_folder

-- A C preprocessor for only what these files use: comments on lines of their own, and conditions that aren't nested. Anything else is an
-- error. bind.preprocess can't be used, since it returns tokens of C without the text between them.
local DEFINED = { WCHAR32 = true }
local function evaluate_condition(line)
	local macro_name = line:match("^#ifdef%s+([%w_]+)%s*$")
	if macro_name then return DEFINED[macro_name] or false end
	local are_all_defined = true
	local remaining_text = line:gsub("defined%(([%w_]+)%)", function(tested_macro_name)
		are_all_defined = are_all_defined and DEFINED[tested_macro_name] or false
		return "1"
	end)
	if remaining_text:gsub("%s*&&%s*1", ""):find("^#if%s+1%s*$") then return are_all_defined end
	return nil
end
local function preprocess_lines(path)
	local lines, is_comment, is_in_condition, is_skipping = {}, false, false, false
	for line in assert(io.open(path, "rb")):lines() do
		local function require_supported(is_supported) if not is_supported then error(path .. ": this isn't read here: " .. line, 0) end end
		if is_comment or line:find("^%s*/%*") then
			local text_after_comment = line:match("%*/(.*)$")
			require_supported(not text_after_comment or not text_after_comment:find("%S"))
			is_comment = not text_after_comment
		elseif line:find("^#") then
			if line:find("^#endif") then
				require_supported(is_in_condition)
				is_in_condition, is_skipping = false, false
			else
				local is_condition_true = evaluate_condition(line)
				require_supported(is_condition_true ~= nil and not is_in_condition)
				is_in_condition, is_skipping = true, not is_condition_true
			end
		elseif not is_skipping then
			require_supported(not line:find("/*", 1, true) and not line:find("\\$") and not line:find("WCHAR32") and not line:find("__%u"))
			lines[#lines + 1] = line
		end
	end
	if is_comment or is_in_condition then error(path .. ": a comment or a condition doesn't end", 0) end
	return lines
end

local function apply_cpp_sed_magic(line)
	if line:find("^[\t ]*XCOMM$") or line:find("^[\t ]*XCOMM[^%w_]") then line = line:gsub("XCOMM", "#", 1) end
	if line:find("^[\t ]*XHASH") then line = line:gsub("XHASH", "#", 1) end
	return (line:gsub("X11_LOCALEDATADIR", "%%S"):gsub("@@$", "\\"))
end

local function build_lines(file_name)
	local lines = {}
	for _, line in ipairs(preprocess_lines(nls_folder .. file_name)) do
		if line ~= "" then lines[#lines + 1] = apply_cpp_sed_magic(line) end
	end
	return lines
end
local function text_from_lines(lines) return #lines > 0 and table.concat(lines, "\n") .. "\n" or "" end

-- For compose.dir and locale.alias: returns the "name: value" lines without the colon, followed by the whole file (nls/Makefile.am).
local function build_name_value_file(file_name)
	local all_lines, lines_without_colons = build_lines(file_name), {}
	for _, line in ipairs(all_lines) do
		if line:find("^[^#][^\t ]*:") then line = line:gsub(":", "", 1) end
		if not line:find("^[^#].*[\t ].*:") then lines_without_colons[#lines_without_colons + 1] = line end
	end
	return text_from_lines(lines_without_colons) .. text_from_lines(all_lines)
end

local written_byte_count = 0
local function write_file(file_name, data)
	local file = assert(io.open(output_folder .. file_name, "wb"))
	file:write(data)
	file:close()
	written_byte_count = written_byte_count + #data
end

local function write_locale_data()
	local compose_dir = build_name_value_file("compose.dir.pre")
	write_file("compose.dir.gz", gzip(compose_dir))
	write_file("locale.alias.gz", gzip(build_name_value_file("locale.alias.pre")))

	local texts_by_directory, directories = {}, {}
	local function add_compose_file(directory)
		if texts_by_directory[directory] then return end
		texts_by_directory[directory] = text_from_lines(build_lines(directory .. "/Compose.pre"))
		directories[#directories + 1] = directory
		for included_directory in ("\n" .. texts_by_directory[directory]):gmatch('\ninclude "%%S/([^/"]+)/Compose"') do add_compose_file(included_directory) end
	end
	for line in compose_dir:gmatch("[^\n]+") do
		local directory, locale = line:match("^([^#%s][^%s:]*)/Compose:?%s+(%S+)")
		local codeset = locale and locale:match("%.([^@]*)")
		if codeset and codeset:lower():gsub("[^%l%d]", "") == "utf8" then add_compose_file(directory) end
	end
	table.sort(directories)

	local file_numbers_by_text, file_count, index_lines = {}, 0, {}
	for position, directory in ipairs(directories) do
		local text = texts_by_directory[directory]
		if not file_numbers_by_text[text] then
			file_count = file_count + 1
			file_numbers_by_text[text] = file_count
			write_file(file_count .. ".gz", gzip(text))
		end
		index_lines[position] = directory .. " " .. file_numbers_by_text[text] .. "\n"
	end
	write_file("index", table.concat(index_lines))
	-- An earlier release can have had more files.
	local obsolete_number = file_count + 1
	while os.remove(output_folder .. obsolete_number .. ".gz") do obsolete_number = obsolete_number + 1 end
	print(output_folder, #directories .. " locale directories, " .. file_count .. " distinct Compose files, " .. written_byte_count .. " bytes")
end

programs.run_main_and_exit("from_libx11.lua", function()
	programs.make_dirs(assert(programs.files.path_from_native_path(output_folder)))
	programs.with_temporary_folder(function(work)
		nls_folder = sources.fetch("libx11", work) .. "/nls/"
		write_locale_data()
	end)
end)
