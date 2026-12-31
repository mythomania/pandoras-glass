-- The system's fonts: what each face is (families, style, languages,
-- coverage, color), and the families the user's configuration prefers.
-- Font files are scanned with HarfBuzz from the few tables that describe a
-- face, and the results cached per directory, kept while the directory's
-- modification time is.
--
--   system_fonts(opts) -> { database, preferred }; opts:
--     hb: text.harfbuzz
--     memory: bind.memory
--     files: list, kind, stat, realpath and open, as linux.files has them
--     config: the configuration (text.fontconfig), whose directories hold
--       the fonts
--     cache: { read() -> text or nil, write(text) }, or nil for none
local describe = require("text.font_names")
local font_file = require("text.font_file")
local fontconfig = require("text.fontconfig")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local lang = require("text.language")
local path = require("path")

local floor = math.floor

-- Bump when what the cache holds, or how, changes.
local CACHE_VERSION = 3

--: local Axis = harfbuzz.Axis
-- langs: "tag:strength,...". cover: the ranges of code points, see pack_ranges.
--: Record = { index = Number, families = List(String), style = String, weight = Number, width = Number, italic = Boolean, fixed = Boolean, langs = String, cover = String, color = Boolean, format = String, axes = List(Axis) }
-- A font file as it was when its faces were read.
--: Scanned = { name = String, stamp = String, faces = List(Record) }
--: Directory = { stamp = String, files = List(Scanned), subdirs = List(String) }
--: Directories = Map(String, Directory)

--: local File = font_file.File
--: local Stat = path.Stat
--: Files = { list = Function({ String }, { Optional(List(path.DirectoryEntry)), Optional(String) }), find_file_type = Function({ String }, { Optional(String) }), stat = Function({ String }, { Optional(Stat), Optional(String) }), realpath = Function({ String }, { Optional(String), Optional(String) }), open = Function({ String }, { Optional(File) }) }
--: Cache = { read = Function({}, { Optional(String) }), write = Function({ String }, {}) }
--: Options = { hb = harfbuzz.M, memory = memories.Memory, files = Files, config = fontconfig.Config, cache = Optional(Cache) }

-- Scanning --------------------------------------------------------------------

-- Tables HarfBuzz reads to describe a face; the outline and bitmap tables
-- are only looked up in the directory.
local DESCRIBE = { "cmap", "name", "OS/2", "head", "hhea", "maxp", "fvar", "avar", "STAT", "meta" }

-- Encodes ranges { first1, last1, ... } as a string of uint32 pairs.
local function pack_ranges(r)
	--: is(r, List(Number))
	--: returns(String)
	local parts = {}
	for i, v in ipairs(r) do
		parts[i] = string.char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216))
	end
	return table.concat(parts)
end

-- Cache -----------------------------------------------------------------------
-- The version, then the directories: strings as <length>:<bytes>, numbers as
-- <number>;, booleans as 1; and 0;, lists as their length and what is in them.

local function put_string(out, s)
	--: is(out, List(String))
	--: is(s, String)
	--: returns()
	out[#out + 1] = #s .. ":"
	out[#out + 1] = s
end

local function put_number(out, v)
	--: is(out, List(String))
	--: returns()
	out[#out + 1] = ("%.17g;"):format(v)
end

local function put_face(out, r)
	--: is(r, Record)
	--: returns()
	put_number(out, r.index)
	put_number(out, #r.families)
	for _, family in ipairs(r.families) do put_string(out, family) end
	put_string(out, r.style)
	put_number(out, r.weight)
	put_number(out, r.width)
	put_number(out, r.italic and 1 or 0)
	put_number(out, r.fixed and 1 or 0)
	put_string(out, r.langs)
	put_string(out, r.cover)
	put_number(out, r.color and 1 or 0)
	put_string(out, r.format)
	put_number(out, #r.axes)
	for _, axis in ipairs(r.axes) do
		put_string(out, axis.tag)
		put_number(out, axis.min)
		put_number(out, axis.default)
		put_number(out, axis.max)
	end
end

local function serialize(directories)
	--: is(directories, Directories)
	--: returns(String)
	local out = {}
	put_number(out, CACHE_VERSION)
	for dir, entry in pairs(directories) do
		put_string(out, dir)
		put_string(out, entry.stamp)
		put_number(out, #entry.files)
		for _, file in ipairs(entry.files) do
			put_string(out, file.name)
			put_string(out, file.stamp)
			put_number(out, #file.faces)
			for _, face in ipairs(file.faces) do put_face(out, face) end
		end
		put_number(out, #entry.subdirs)
		for _, sub in ipairs(entry.subdirs) do put_string(out, sub) end
	end
	return table.concat(out)
end

-- Reads what serialize wrote; fails when the text is something else. at: the
-- next byte.
local Reader = {}
Reader.__index = Reader

function Reader:number()
	local digits, after = self.text:match("^([^;:]+);()", self.at)
	self.at = assert(after)
	return assert(tonumber(digits))
end

function Reader:string()
	local digits, from = self.text:match("^(%d+):()", self.at)
	local after = assert(from) + assert(tonumber(digits))
	assert(after <= #self.text + 1)
	self.at = after
	return self.text:sub(from, after - 1)
end

function Reader:strings()
	local list = {}
	for i = 1, self:number() do list[i] = self:string() end
	return list
end

function Reader:axes()
	local axes = {}
	--: is(axes, List(Axis))
	for i = 1, self:number() do
		axes[i] = { tag = self:string(), min = self:number(), default = self:number(), max = self:number() }
	end
	return axes
end

function Reader:faces()
	local faces = {}
	--: is(faces, List(Record))
	for i = 1, self:number() do
		faces[i] = {
			index = self:number(), families = self:strings(), style = self:string(), weight = self:number(),
			width = self:number(), italic = self:number() == 1, fixed = self:number() == 1, langs = self:string(), cover = self:string(),
			color = self:number() == 1, format = self:string(), axes = self:axes(),
		}
	end
	return faces
end

function Reader:files()
	local files = {}
	--: is(files, List(Scanned))
	for i = 1, self:number() do files[i] = { name = self:string(), stamp = self:string(), faces = self:faces() } end
	return files
end

local function deserialize(text)
	--: is(text, String)
	--: returns(Directories)
	local reader = setmetatable({ text = text, at = 1 }, Reader)
	assert(reader:number() == CACHE_VERSION)
	local directories = {}
	--: is(directories, Directories)
	while reader.at <= #text do
		local dir = reader:string()
		directories[dir] = { stamp = reader:string(), files = reader:files(), subdirs = reader:strings() }
	end
	return directories
end

-- What changes when a file or directory does.
local function stamp_of(st)
	--: is(st, Stat)
	--: returns(String)
	return st.mtime .. "." .. st.mtime_nsec .. ":" .. st.size
end

-- A language tag as fontconfig names languages: an ISO 639 language and
-- the territory, lower case ("zh-tw"). fontconfig has no scripts, so the
-- region CLDR's likely subtags give the tag stands for its script
-- (zh-Hant -> zh-tw, zh-Hans -> zh-cn).
local function fontconfig_lang(tag)
	local m = lang.maximize(tag)
	if not m then return nil end
	return (m.language .. (m.region and ("-" .. m.region) or "")):lower()
end

return function(opts)
	--: is(opts, Options)
	local files, config, memory = opts.files, opts.config, opts.memory

	local Face = {}
	Face.__index = Face

	-- Whether the face maps code point cp to a glyph.
	function Face:has(cp) return self:has_any(cp, cp) end

	-- Whether it has a glyph for any code point of first..last.
	function Face:has_any(first, last)
		local r = self.ranges
		if not r then
			r = memory.uint32s_from_string(self.cover)
			self.ranges = r
		end
		local lo, hi = 0, #self.cover / 8 - 1
		while lo <= hi do
			local mid = floor((lo + hi) / 2)
			if last < r:get(2 * mid) then
				hi = mid - 1
			elseif first > r:get(2 * mid + 1) then
				lo = mid + 1
			else
				return true
			end
		end
		return false
	end
	--: extends(Face, fonts.Record)

	-- Describes face index of a font file, or returns nil for one that can't be
	-- drawn.
	local function describe_face(tables, index)
		--: is(tables, font_file.Tables)
		--: is(index, Number)
		--: returns(Optional(Record))
		local outlines = tables.glyf and "TrueType" or tables["CFF "] and "CFF" or tables.CFF2 and "CFF2"
		local bitmaps = (tables.CBDT and tables.CBLC) or tables.sbix
		if not (outlines or bitmaps) or not tables.cmap or not tables.head then return nil end
		local data = {}
		for _, t in ipairs(DESCRIBE) do
			local one = tables[t]
			if one and one.size > 0 and one.size < 64 * 1024 * 1024 then data[t] = one:read_all_bytes() end
		end
		local face = opts.hb.face_from_tables(data)
		local font = opts.hb.font(face, face.upem)
		local os2, post = face:table("OS/2"), tables.post
		local families, style, langs = describe.names(face, os2)
		if #families == 0 then return nil end
		local lang_list = {}
		for l, strength in pairs(langs) do lang_list[#lang_list + 1] = l .. ":" .. strength end
		table.sort(lang_list)
		return {
			index = index,
			families = families,
			style = style,
			weight = font:style("wght"),
			width = font:style("wdth"),
			italic = font:style("ital") >= 0.5 or font:style("slnt") ~= 0,
			fixed = describe.is_fixed(os2, post and post:part(12, 4)),
			langs = table.concat(lang_list, ","),
			cover = pack_ranges(face:unicodes()),
			color = (tables.COLR and true) or (bitmaps and true) or false,
			format = outlines or "bitmap",
			axes = face:axes(),
		}
	end

	-- The faces of a font file (a list of records, empty for a file that
	-- isn't a font that can be drawn).
	local function scan_file(file)
		local f = files.open(file)
		if not f then return {} end
		local out = {}
		for i, tables in ipairs(font_file.faces(f)) do
			local worked, face = pcall(function() return describe_face(tables, i - 1) end)
			if worked then out[#out + 1] = face end
		end
		f:close()
		return out
	end

	-- A directory with this stamp, read; what is known of its files as they
	-- were (previous) is reused.
	local function read_directory(dir, stamp, previous)
		--: is(previous, Optional(Directory))
		--: returns(Directory)
		local known = {}
		if previous then
			for _, file in ipairs(previous.files) do known[file.name] = file end
		end
		local entry = { stamp = stamp, files = {}, subdirs = {} }
		--: is(entry, Directory)
		for _, e in ipairs(files.list(dir) or {}) do
			local full = path.join(dir, e.name)
			local kind = e.file_type == "link" and files.find_file_type(full) or e.file_type
			local st = kind == "file" and files.stat(full)
			if kind == "dir" then
				entry.subdirs[#entry.subdirs + 1] = e.name
			elseif st then
				local file = known[e.name]
				--: is(file, Optional(Scanned))
				if not file or file.stamp ~= stamp_of(st) then
					file = { name = e.name, stamp = stamp_of(st), faces = scan_file(full) }
				end
				if #file.faces > 0 then entry.files[#entry.files + 1] = file end
			end
		end
		return entry
	end

	-- Walks dir and its subdirectories, calling add(file, records) for each
	-- font file. A directory in known whose stamp is unchanged isn't read
	-- again; fresh gets those that are there now.
	--: Fresh = { directories = Directories, changed = Boolean }
	local function walk(dir, known, fresh, add, visited)
		--: is(known, Directories)
		--: is(fresh, Fresh)
		--: is(add, Function({ String, List(Record) }, {}))
		--: returns()
		local real = files.realpath(dir) or dir
		if visited[real] or not config:accept_filename(dir) then return end
		visited[real] = true
		local st = files.stat(dir)
		if not st or files.find_file_type(dir) ~= "dir" then return end
		local entry = known[dir]
		if not entry or entry.stamp ~= stamp_of(st) then
			entry = read_directory(dir, stamp_of(st), entry)
			fresh.changed = true
		end
		fresh.directories[dir] = entry
		for _, scanned in ipairs(entry.files) do
			local file = path.join(dir, scanned.name)
			if config:accept_filename(file) then add(file, scanned.faces) end
		end
		for _, sub in ipairs(entry.subdirs) do walk(path.join(dir, sub), known, fresh, add, visited) end
	end

	local function load_cache()
		local text = opts.cache and opts.cache.read()
		if not text then return {} end
		local worked, value = pcall(function() return deserialize(text) end)
		return worked and value or {}
	end

	local database = nil
	--: is(database, Optional(fonts.Database))

	-- The system's faces, scanned when first asked for: { faces, by_family }. A
	-- face is { file, index, families, style, weight, width, italic, langs
	-- ({ [tag] = strength: 3 design language, 2 localized name, 1 supported or
	-- charset }), color, format, axes (a list of { tag, min, default, max }) } with has(cp)
	-- and has_any(first, last) answering coverage; by_family[text.font_names' family_key(name)] is the
	-- faces of a family.
	local function read_database()
		--: returns(fonts.Database)
		if database then return database end
		local known = load_cache()
		-- changed: whether a directory was read.
		local fresh = { directories = {}, changed = false }
		--: is(fresh, Fresh)
		local faces, by_family = {}, {}
		local seen = {}
		local function add(file, records)
			--: is(file, String)
			--: is(records, List(Record))
			--: returns()
			local real = files.realpath(file) or file
			if seen[real] then return end
			seen[real] = true
			for _, r in ipairs(records) do
				local props = { file = file, family = r.families, style = { r.style }, fontformat = r.format,
					scalable = true, color = r.color, variable = #r.axes > 0 }
				--: is(props, fontconfig.Given)
				if config:accept(props) then
					local langs = {}
					for t, s in r.langs:gmatch("([^,:]+):(%d)") do langs[t] = tonumber(s) end
					local face = setmetatable({
						file = file, index = r.index, families = r.families, style = r.style, weight = r.weight,
						width = r.width, italic = r.italic, fixed = r.fixed, langs = langs, color = r.color, format = r.format,
						axes = r.axes, cover = r.cover, ranges = nil,
					}, Face)
					faces[#faces + 1] = face
					for _, fam in ipairs(r.families) do
						local k = describe.family_key(fam)
						local family = by_family[k] or {}
						family[#family + 1] = face
						by_family[k] = family
					end
				end
			end
		end
		local visited = {}
		for _, dir in ipairs(config.dirs) do walk(dir, known, fresh, add, visited) end
		if opts.cache and fresh.changed then opts.cache.write(serialize(fresh.directories)) end
		local read = { faces = faces, by_family = by_family }
		--: is(read, fonts.Database)
		database = read
		return read
	end

	local preferences = {}

	-- Families the configuration prefers for text in these families (or sans-serif) in language tag
	-- (BCP 47, or nil): a list of { name, strong }, strong meaning the
	-- configuration binds it strongly (it outranks the language a face is made
	-- for).
	local function preferred(tag, families)
		--: is(tag, Optional(String))
		--: is(families, Optional(List(String)))
		--: returns(List(fonts.Preference))
		local key = (tag or "") .. "\0" .. table.concat(families or {}, "\0")
		local p = preferences[key]
		if p then return p end
		p = {}
		--: is(p, List(fonts.Preference))
		local fc_lang = tag and fontconfig_lang(tag)
		local pattern, bindings = config:substitute({ family = families or { "sans-serif" }, lang = fc_lang and { fc_lang } or nil })
		local bound = bindings and bindings.family or {}
		for i, name in ipairs(pattern.family or {}) do
			-- A rule can add a family that is a number, which fontconfig ignores.
			if type(name) == "string" then p[#p + 1] = { name, bound[i] ~= "weak" } end
		end
		preferences[key] = p
		return p
	end

	local M = { database = read_database, preferred = preferred }
	--: is(M, fonts.System)
	return M
end
