-- The fonts of the system: what each face is, and which families the user's configuration prefers.
--
-- Scans font files with HarfBuzz, from the few tables that describe a face. The results are cached for each directory, and used as long as
-- its modification time and size are the same.
--
-- Options:
--   files: The functions of linux.files, or ones that do the same.
--   config (text.fontconfig): Its directories contain the fonts.
--   cache: Where results are kept between runs. nil: Nowhere.
local describe = require("text.font_names")
local font_file = require("text.font_file")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local lang = require("text.language")
local path = require("path")

local floor = math.floor

-- Has to change whenever the content or format of the cache does.
local CACHE_VERSION = 3

--: local Axis = harfbuzz.AxisInfo
-- serialized_languages: "tag:strength,...", with the strengths of text.font_names. packed_code_point_ranges: See pack_code_point_ranges.
--: ScannedFace = { index = Number, family_names = List(String), style_name = String, weight = Number, width = Number, is_italic = Boolean, is_monospaced = Boolean, serialized_languages = String, packed_code_point_ranges = String, has_color_glyphs = Boolean, outline_format = String, axes = List(Axis) }
-- A font file as it was when its faces were read.
--: ScannedFontFile = { name = String, modification_stamp = String, face_descriptions = List(ScannedFace) }
--: ScannedDirectory = { modification_stamp = String, font_files = List(ScannedFontFile), subdirectory_names = List(String) }
--: DirectoriesByPath = Map(String, ScannedDirectory)

--: local File = font_file.FontFile
--: local Stat = path.Stat
local FileAccess = {} --: is_interface(FileAccess)
function FileAccess.list_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(List(path.DirectoryEntry)), Optional(String))
end
function FileAccess.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function FileAccess.stat(file_path)
	--: is(file_path, String)
	--: returns(Optional(Stat), Optional(String))
end
function FileAccess.realpath(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileAccess.open_file_for_reading(file_path)
	--: is(file_path, String)
	--: returns(Optional(File))
end
local CacheStorage = {} --: is_interface(CacheStorage)
function CacheStorage.read_cache()
	--: returns(Optional(String))
end
function CacheStorage.write_cache(content)
	--: is(content, String)
	--: returns()
end
--: Options = { harfbuzz = harfbuzz.HarfBuzz, memory = memories.Memory, files = FileAccess, config = fontconfig.Config, cache = Optional(CacheStorage) }

-- Scanning --------------------------------------------------------------------

-- The tables that HarfBuzz reads to describe a face. For outlines and bitmaps, only whether the table exists matters.
local DESCRIPTIVE_TABLE_TAGS = { "cmap", "name", "OS/2", "head", "hhea", "maxp", "fvar", "avar", "STAT", "meta" }

-- Packs ranges { first, last, first, last, ... } into a string of little-endian uint32 numbers.
local function pack_code_point_ranges(ranges)
	--: is(ranges, List(Number))
	--: returns(String)
	local parts = {}
	for i, value in ipairs(ranges) do
		parts[i] = string.char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 16777216))
	end
	return table.concat(parts)
end

-- Cache -----------------------------------------------------------------------
-- The format: the version, then the directories. Strings are <length>:<bytes>, numbers <number>;, booleans 1; or 0;, and lists their length
-- and then their items.

local function append_string(parts, text)
	--: is(parts, List(String))
	--: is(text, String)
	--: returns()
	parts[#parts + 1] = #text .. ":"
	parts[#parts + 1] = text
end

local function append_number(parts, value)
	--: is(parts, List(String))
	--: returns()
	parts[#parts + 1] = ("%.17g;"):format(value)
end

local function append_face_description(parts, face_description)
	--: is(face_description, ScannedFace)
	--: returns()
	append_number(parts, face_description.index)
	append_number(parts, #face_description.family_names)
	for _, family in ipairs(face_description.family_names) do append_string(parts, family) end
	append_string(parts, face_description.style_name)
	append_number(parts, face_description.weight)
	append_number(parts, face_description.width)
	append_number(parts, face_description.is_italic and 1 or 0)
	append_number(parts, face_description.is_monospaced and 1 or 0)
	append_string(parts, face_description.serialized_languages)
	append_string(parts, face_description.packed_code_point_ranges)
	append_number(parts, face_description.has_color_glyphs and 1 or 0)
	append_string(parts, face_description.outline_format)
	append_number(parts, #face_description.axes)
	for _, axis in ipairs(face_description.axes) do
		append_string(parts, axis.tag)
		append_number(parts, axis.min)
		append_number(parts, axis.default)
		append_number(parts, axis.max)
	end
end

local function serialize(directory_by_path)
	--: is(directory_by_path, DirectoriesByPath)
	--: returns(String)
	local parts = {}
	append_number(parts, CACHE_VERSION)
	for dir, entry in pairs(directory_by_path) do
		append_string(parts, dir)
		append_string(parts, entry.modification_stamp)
		append_number(parts, #entry.font_files)
		for _, file in ipairs(entry.font_files) do
			append_string(parts, file.name)
			append_string(parts, file.modification_stamp)
			append_number(parts, #file.face_descriptions)
			for _, face_description in ipairs(file.face_descriptions) do append_face_description(parts, face_description) end
		end
		append_number(parts, #entry.subdirectory_names)
		for _, subdirectory_name in ipairs(entry.subdirectory_names) do append_string(parts, subdirectory_name) end
	end
	return table.concat(parts)
end

-- Reads what `serialize` returned. Raises an error for anything else. position: Of the next byte.
local CacheReader = {}
CacheReader.__index = CacheReader

function CacheReader:read_number()
	local digits, next_position = self.text:match("^([^;:]+);()", self.position)
	self.position = assert(next_position)
	return assert(tonumber(digits))
end

function CacheReader:read_string()
	local digits, start_position = self.text:match("^(%d+):()", self.position)
	local next_position = assert(start_position) + assert(tonumber(digits))
	assert(next_position <= #self.text + 1)
	self.position = next_position
	return self.text:sub(start_position, next_position - 1)
end

function CacheReader:read_strings()
	local strings = {}
	for index = 1, self:read_number() do strings[index] = self:read_string() end
	return strings
end

function CacheReader:read_axes()
	local axes = {}
	--: is(axes, List(Axis))
	for index = 1, self:read_number() do
		axes[index] = { tag = self:read_string(), min = self:read_number(), default = self:read_number(), max = self:read_number() }
	end
	return axes
end

function CacheReader:read_face_descriptions()
	local face_descriptions = {}
	--: is(face_descriptions, List(ScannedFace))
	for index = 1, self:read_number() do
		face_descriptions[index] = {
			index = self:read_number(), family_names = self:read_strings(), style_name = self:read_string(), weight = self:read_number(),
			width = self:read_number(), is_italic = self:read_number() == 1, is_monospaced = self:read_number() == 1, serialized_languages = self:read_string(), packed_code_point_ranges = self:read_string(),
			has_color_glyphs = self:read_number() == 1, outline_format = self:read_string(), axes = self:read_axes(),
		}
	end
	return face_descriptions
end

function CacheReader:read_font_files()
	local font_files = {}
	--: is(font_files, List(ScannedFontFile))
	for index = 1, self:read_number() do font_files[index] = { name = self:read_string(), modification_stamp = self:read_string(), face_descriptions = self:read_face_descriptions() } end
	return font_files
end

local function deserialize(text)
	--: is(text, String)
	--: returns(DirectoriesByPath)
	local reader = setmetatable({ text = text, position = 1 }, CacheReader)
	assert(reader:read_number() == CACHE_VERSION)
	local directory_by_path = {}
	--: is(directory_by_path, DirectoriesByPath)
	while reader.position <= #text do
		local directory_path = reader:read_string()
		directory_by_path[directory_path] = { modification_stamp = reader:read_string(), font_files = reader:read_font_files(), subdirectory_names = reader:read_strings() }
	end
	return directory_by_path
end

-- Returns text that is different after the file or directory was modified.
local function get_modification_stamp(stat)
	--: is(stat, Stat)
	--: returns(String)
	return stat.mtime .. "." .. stat.mtime_nsec .. ":" .. stat.size
end

-- Returns a language tag in the form of fontconfig: a language and a territory in lowercase, such as "zh-tw". fontconfig has no scripts, so
-- the likely region stands for the script: zh-Hant gives zh-tw, zh-Hans zh-cn.
local function get_fontconfig_language(language_tag)
	local maximized_tag = lang.maximize(language_tag)
	if not maximized_tag then return nil end
	return (maximized_tag.language .. (maximized_tag.region and ("-" .. maximized_tag.region) or "")):lower()
end

return function(options)
	--: is(options, Options)
	--: returns(fonts.SystemFonts)
	local files, config, memory = options.files, options.config, options.memory

	local SystemFace = {}
	SystemFace.__index = SystemFace

	-- Returns whether the face has a glyph for the code point.
	function SystemFace:has_code_point(code_point) return self:has_code_point_in_range(code_point, code_point) end

	-- Returns whether it has a glyph for any code point from first to last.
	function SystemFace:has_code_point_in_range(first_code_point, last_code_point)
		local ranges = self.code_point_ranges
		if not ranges then
			ranges = memory.uint32s_from_string(self.packed_code_point_ranges)
			self.code_point_ranges = ranges
		end
		local low, high = 0, #self.packed_code_point_ranges / 8 - 1
		while low <= high do
			local middle = floor((low + high) / 2)
			if last_code_point < ranges:get(2 * middle) then
				high = middle - 1
			elseif first_code_point > ranges:get(2 * middle + 1) then
				low = middle + 1
			else
				return true
			end
		end
		return false
	end
	--: extends(SystemFace, fonts.SystemFace)

	-- Returns nil for a face that can't be drawn. face_index: From 0.
	local function describe_face(tables, face_index)
		--: is(tables, font_file.FontTablesByTag)
		--: is(face_index, Number)
		--: returns(Optional(ScannedFace))
		local outline_format = tables.glyf and "TrueType" or tables["CFF "] and "CFF" or tables.CFF2 and "CFF2"
		local has_bitmaps = (tables.CBDT and tables.CBLC) or tables.sbix
		if not (outline_format or has_bitmaps) or not tables.cmap or not tables.head then return nil end
		local view_by_table_tag = {}
		for _, table_tag in ipairs(DESCRIPTIVE_TABLE_TAGS) do
			local font_table = tables[table_tag]
			if font_table and font_table.size > 0 and font_table.size < 64 * 1024 * 1024 then view_by_table_tag[table_tag] = font_table:read_all_bytes() end
		end
		local face = options.harfbuzz.create_face_from_tables(view_by_table_tag)
		local font = options.harfbuzz.create_font(face, face.units_per_em)
		local os2_table, post_table = face:read_table("OS/2"), tables.post
		local family_names, style_name, strength_by_language = describe.read_names(face, os2_table)
		if #family_names == 0 then return nil end
		local serialized_languages = {}
		for language_tag, strength in pairs(strength_by_language) do serialized_languages[#serialized_languages + 1] = language_tag .. ":" .. strength end
		table.sort(serialized_languages)
		return {
			index = face_index,
			family_names = family_names,
			style_name = style_name,
			weight = font:get_style_value("wght"),
			width = font:get_style_value("wdth"),
			is_italic = font:get_style_value("ital") >= 0.5 or font:get_style_value("slnt") ~= 0,
			is_monospaced = describe.is_monospaced(os2_table, post_table and post_table:read_range(12, 4)),
			serialized_languages = table.concat(serialized_languages, ","),
			packed_code_point_ranges = pack_code_point_ranges(face:list_code_point_ranges()),
			has_color_glyphs = (tables.COLR and true) or (has_bitmaps and true) or false,
			outline_format = outline_format or "bitmap",
			axes = face:list_axes(),
		}
	end

	-- Returns the faces that can be drawn. Empty if the file isn't a font.
	local function scan_file(font_path)
		local opened_file = files.open_file_for_reading(font_path)
		if not opened_file then return {} end
		local face_descriptions = {}
		for face_number, tables in ipairs(font_file.list_face_tables(opened_file)) do
			local worked, face_description = pcall(function() return describe_face(tables, face_number - 1) end)
			if worked then face_descriptions[#face_descriptions + 1] = face_description end
		end
		opened_file:close()
		return face_descriptions
	end

	-- Scans a directory. Reuses what is known of files that are the same as in previous_directory.
	local function read_directory(directory_path, modification_stamp, previous_directory)
		--: is(previous_directory, Optional(ScannedDirectory))
		--: returns(ScannedDirectory)
		local previous_file_by_name = {}
		if previous_directory then
			for _, file in ipairs(previous_directory.font_files) do previous_file_by_name[file.name] = file end
		end
		local directory = { modification_stamp = modification_stamp, font_files = {}, subdirectory_names = {} }
		--: is(directory, ScannedDirectory)
		for _, directory_entry in ipairs(files.list_directory(directory_path) or {}) do
			local entry_path = path.join(directory_path, directory_entry.name)
			local file_type = directory_entry.file_type == "link" and files.find_file_type(entry_path) or directory_entry.file_type
			local stat = file_type == "file" and files.stat(entry_path)
			if file_type == "dir" then
				directory.subdirectory_names[#directory.subdirectory_names + 1] = directory_entry.name
			elseif stat then
				local font_file_scan = previous_file_by_name[directory_entry.name]
				--: is(font_file_scan, Optional(ScannedFontFile))
				if not font_file_scan or font_file_scan.modification_stamp ~= get_modification_stamp(stat) then
					font_file_scan = { name = directory_entry.name, modification_stamp = get_modification_stamp(stat), face_descriptions = scan_file(entry_path) }
				end
				if #font_file_scan.face_descriptions > 0 then directory.font_files[#directory.font_files + 1] = font_file_scan end
			end
		end
		return directory
	end

	-- Calls add_file for each font file in the directory and its subdirectories. Doesn't read a cached directory again if its modification
	-- stamp is the same. Adds the directories that exist now to `update`.
	--: DirectoryUpdate = { directory_by_path = DirectoriesByPath, has_changed = Boolean }
	local function walk_directory(directory_path, cached_directory_by_path, update, add_file, is_visited)
		--: is(cached_directory_by_path, DirectoriesByPath)
		--: is(update, DirectoryUpdate)
		--: is(add_file, Function({ String, List(ScannedFace) }, {}))
		--: returns()
		local resolved_path = files.realpath(directory_path) or directory_path
		if is_visited[resolved_path] or not config:accepts_path(directory_path) then return end
		is_visited[resolved_path] = true
		local stat = files.stat(directory_path)
		if not stat or files.find_file_type(directory_path) ~= "dir" then return end
		local directory = cached_directory_by_path[directory_path]
		if not directory or directory.modification_stamp ~= get_modification_stamp(stat) then
			directory = read_directory(directory_path, get_modification_stamp(stat), directory)
			update.has_changed = true
		end
		update.directory_by_path[directory_path] = directory
		for _, font_file_scan in ipairs(directory.font_files) do
			local font_path = path.join(directory_path, font_file_scan.name)
			if config:accepts_path(font_path) then add_file(font_path, font_file_scan.face_descriptions) end
		end
		for _, subdirectory_name in ipairs(directory.subdirectory_names) do walk_directory(path.join(directory_path, subdirectory_name), cached_directory_by_path, update, add_file, is_visited) end
	end

	local function load_cache()
		local text = options.cache and options.cache.read_cache()
		if not text then return {} end
		local worked, directory_by_path = pcall(function() return deserialize(text) end)
		return worked and directory_by_path or {}
	end

	local cached_database = nil
	--: is(cached_database, Optional(fonts.SystemFaceDatabase))

	-- Scans the directories the first time.
	local function get_database()
		--: returns(fonts.SystemFaceDatabase)
		if cached_database then return cached_database end
		local cached_directory_by_path = load_cache()
		-- has_changed: Whether a directory was read.
		local update = { directory_by_path = {}, has_changed = false }
		--: is(update, DirectoryUpdate)
		local faces, by_family = {}, {}
		local is_file_added = {}
		local function add_file(font_path, face_descriptions)
			--: is(font_path, String)
			--: is(face_descriptions, List(ScannedFace))
			--: returns()
			local resolved_path = files.realpath(font_path) or font_path
			if is_file_added[resolved_path] then return end
			is_file_added[resolved_path] = true
			for _, face_description in ipairs(face_descriptions) do
				local properties = { file = font_path, family = face_description.family_names, style = { face_description.style_name }, fontformat = face_description.outline_format,
					scalable = true, color = face_description.has_color_glyphs, variable = #face_description.axes > 0 }
				--: is(properties, fontconfig.FontProperties)
				if config:accepts_font(properties) then
					local strength_by_language = {}
					for language_tag, strength in face_description.serialized_languages:gmatch("([^,:]+):(%d)") do strength_by_language[language_tag] = tonumber(strength) end
					local face = setmetatable({
						file = font_path, index = face_description.index, family_names = face_description.family_names, style_name = face_description.style_name, weight = face_description.weight,
						width = face_description.width, is_italic = face_description.is_italic, is_monospaced = face_description.is_monospaced, strength_by_language = strength_by_language, has_color_glyphs = face_description.has_color_glyphs, outline_format = face_description.outline_format,
						axes = face_description.axes, packed_code_point_ranges = face_description.packed_code_point_ranges, code_point_ranges = nil,
					}, SystemFace)
					faces[#faces + 1] = face
					for _, family_name in ipairs(face_description.family_names) do
						local family_key = describe.get_family_key(family_name)
						local faces_of_family = by_family[family_key] or {}
						faces_of_family[#faces_of_family + 1] = face
						by_family[family_key] = faces_of_family
					end
				end
			end
		end
		local is_visited = {}
		for _, directory_path in ipairs(config.directories) do walk_directory(directory_path, cached_directory_by_path, update, add_file, is_visited) end
		if options.cache and update.has_changed then options.cache.write_cache(serialize(update.directory_by_path)) end
		local loaded_database = { faces = faces, faces_by_family_key = by_family }
		--: is(loaded_database, fonts.SystemFaceDatabase)
		cached_database = loaded_database
		return loaded_database
	end

	local preferences_by_request = {}

	-- Returns the families that the configuration prefers for text in these families (nil: sans-serif) and this language (BCP 47, or nil).
	-- is_strong: The binding is strong, so the family is more important than the language that a face is made for.
	local function list_preferred_families(language_tag, family_names)
		--: is(language_tag, Optional(String))
		--: is(family_names, Optional(List(String)))
		--: returns(List(fonts.FamilyPreference))
		local request_key = (language_tag or "") .. "\0" .. table.concat(family_names or {}, "\0")
		local family_preferences = preferences_by_request[request_key]
		if family_preferences then return family_preferences end
		family_preferences = {}
		--: is(family_preferences, List(fonts.FamilyPreference))
		local fontconfig_language = language_tag and get_fontconfig_language(language_tag)
		local pattern, bindings = config:substitute_pattern({ family = family_names or { "sans-serif" }, lang = fontconfig_language and { fontconfig_language } or nil })
		local binding_by_index = bindings and bindings.family or {}
		for i, name in ipairs(pattern.family or {}) do
			-- A rule can add a family that is a number. fontconfig ignores it.
			if type(name) == "string" then family_preferences[#family_preferences + 1] = { family_name = name, is_strong = binding_by_index[i] ~= "weak" } end
		end
		preferences_by_request[request_key] = family_preferences
		return family_preferences
	end

	local system_fonts = { get_database = get_database, list_preferred_families = list_preferred_families }
	--: is(system_fonts, fonts.SystemFonts)
	return system_fonts
end
