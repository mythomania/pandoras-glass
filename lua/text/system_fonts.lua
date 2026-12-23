-- The system's fonts: what each face is (families, style, languages,
-- coverage, color), and the families the user's configuration prefers.
-- Font files are scanned with HarfBuzz from the few tables that describe a
-- face, and the results cached per directory, kept while the directory's
-- modification time is.
--
--   system_fonts(opts) -> { database, preferred }; opts:
--     hb: system.harfbuzz's functions
--     memory: system.memory
--     files: system.files' list, kind, stat, realpath and open
--     config: the configuration (text.fontconfig), whose directories hold
--       the fonts
--     cache: { read() -> text or nil, write(text) }, or nil for none
local describe = require("text.font_names")
local lang = require("text.language")
local path = require("system.path")

local floor = math.floor

-- Bump when the records' contents change.
local CACHE_VERSION = 1

-- Scanning --------------------------------------------------------------------

local function u16(s, o) return s:byte(o) * 256 + s:byte(o + 1) end
local function u32(s, o) return u16(s, o) * 65536 + u16(s, o + 2) end

-- Tables HarfBuzz reads to describe a face; the outline and bitmap tables
-- are only looked up in the directory.
local DESCRIBE = { "cmap", "name", "OS/2", "head", "hhea", "maxp", "fvar", "avar", "STAT", "meta" }

local function sorted_keys(t)
	local out = {}
	for k in pairs(t) do out[#out + 1] = k end
	table.sort(out)
	return out
end

-- Encodes ranges { first1, last1, ... } as a string of uint32 pairs.
local function pack_ranges(r)
	local parts = {}
	for i, v in ipairs(r) do
		parts[i] = string.char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216))
	end
	return table.concat(parts)
end

-- Cache -----------------------------------------------------------------------

local function stat_key(st)
	return st and (st.mtime .. "." .. (st.mtime_ns or 0) .. ":" .. st.size) or nil
end

-- Values as text: s<length>:<bytes>, n<number>;, t, f, and tables as
-- { key value ... }.
local function serialize(v, out)
	local t = type(v)
	if t == "string" then
		out[#out + 1] = "s" .. #v .. ":"
		out[#out + 1] = v
	elseif t == "number" then
		out[#out + 1] = ("n%.17g;"):format(v)
	elseif t == "boolean" then
		out[#out + 1] = v and "t" or "f"
	else
		out[#out + 1] = "{"
		for k, e in pairs(v) do
			serialize(k, out)
			serialize(e, out)
		end
		out[#out + 1] = "}"
	end
end

-- The value at byte i of text and the byte after it; an error when it isn't
-- one.
local function deserialize(text, i)
	local kind = text:sub(i, i)
	if kind == "s" then
		local _, colon, n = text:find("^(%d+):", i + 1)
		local last = colon + tonumber(n)
		assert(last <= #text)
		return text:sub(colon + 1, last), last + 1
	elseif kind == "n" then
		local _, last, n = text:find("^([^;]+);", i + 1)
		return assert(tonumber(n)), last + 1
	elseif kind == "t" or kind == "f" then
		return kind == "t", i + 1
	end
	assert(kind == "{")
	local out = {}
	i = i + 1
	while text:sub(i, i) ~= "}" do
		local k, v
		k, i = deserialize(text, i)
		v, i = deserialize(text, i)
		out[k] = v
	end
	return out, i + 1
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
	local M = {}
	local files, config, memory = opts.files, opts.config, opts.memory

	local Face = {}
	Face.__index = Face

	-- Whether the face maps code point cp to a glyph.
	function Face:has(cp)
		local r = self.ranges
		if not r then
			r = memory.words(self.cover)
			self.ranges, self.nranges = r, #self.cover / 8
		end
		local lo, hi = 0, self.nranges - 1
		while lo <= hi do
			local mid = floor((lo + hi) / 2)
			if cp < r[2 * mid] then
				hi = mid - 1
			elseif cp > r[2 * mid + 1] then
				lo = mid + 1
			else
				return true
			end
		end
		return false
	end

	-- Describes face index of an open font file whose table directory starts
	-- at off, or returns nil for one that can't be drawn.
	local function describe_face(f, off, index)
		f:seek(off)
		local hdr = f:read(12)
		if not hdr or #hdr < 12 then return nil end
		local n = u16(hdr, 5)
		local dir = f:read(16 * n)
		if not dir or #dir < 16 * n then return nil end
		local tables = {}
		for i = 0, n - 1 do
			local o = 16 * i + 1
			tables[dir:sub(o, o + 3)] = { u32(dir, o + 8), u32(dir, o + 12) }
		end
		local outlines = tables.glyf and "TrueType" or tables["CFF "] and "CFF" or tables.CFF2 and "CFF2"
		local bitmaps = (tables.CBDT and tables.CBLC) or tables.sbix
		if not (outlines or bitmaps) or not tables.cmap or not tables.head then return nil end
		local data = {}
		for _, t in ipairs(DESCRIBE) do
			local loc = tables[t]
			if loc and loc[2] > 0 and loc[2] < 64 * 1024 * 1024 then
				f:seek(loc[1])
				data[t] = f:read(loc[2])
			end
		end
		local ok, face = pcall(opts.hb.face_from_tables, data)
		if not ok then return nil end
		local font = opts.hb.font(face, face.upem)
		local families, style, langs = describe.names(face, data["OS/2"])
		if #families == 0 then return nil end
		local axes = {}
		for _, a in ipairs(face:axes()) do axes[#axes + 1] = { a.tag, a.min, a.default, a.max } end
		local lang_list = {}
		for _, l in ipairs(sorted_keys(langs)) do lang_list[#lang_list + 1] = l .. ":" .. langs[l] end
		return {
			index = index,
			families = families,
			style = style,
			weight = font:style("wght"),
			width = font:style("wdth"),
			italic = font:style("ital") >= 0.5 or font:style("slnt") ~= 0,
			langs = table.concat(lang_list, ","),
			cover = pack_ranges(face:unicodes()),
			color = (tables.COLR and true) or (bitmaps and true) or false,
			format = outlines or "bitmap",
			axes = axes,
		}
	end

	-- The faces of a font file (a list of records, empty for a file that
	-- isn't a font that can be drawn).
	local function scan_file(file)
		local f = files.open(file)
		if not f then return {} end
		local head = f:read(12)
		local out = {}
		if head and #head == 12 then
			local tag = head:sub(1, 4)
			local offsets
			if tag == "ttcf" then
				local n = u32(head, 9)
				if n > 0 and n < 10000 then
					local t = f:read(4 * n)
					if t and #t == 4 * n then
						offsets = {}
						for i = 0, n - 1 do offsets[i + 1] = u32(t, 4 * i + 1) end
					end
				end
			elseif tag == "\0\1\0\0" or tag == "OTTO" or tag == "true" then
				offsets = { 0 }
			end
			for i, off in ipairs(offsets or {}) do
				local ok, rec = pcall(describe_face, f, off, i - 1)
				if ok and rec then out[#out + 1] = rec end
			end
		end
		f:close()
		return out
	end

	-- Walks dir and its subdirectories, reusing what cache.dirs knows about a
	-- directory whose mtime is unchanged; fills fresh.dirs and calls
	-- add(file, records) for each font file.
	local function walk(dir, cache, fresh, add, visited)
		local real = files.realpath(dir) or dir
		if visited[real] or not config:accept_filename(dir) then return end
		visited[real] = true
		local st = files.stat(dir)
		if not st or files.kind(dir) ~= "dir" then return end
		local key = stat_key(st)
		local old = cache.dirs[dir]
		local entry
		if old and old.stamp == key then
			entry = old
		else
			fresh.changed = true
			entry = { stamp = key, files = {}, subdirs = {} }
			local previous = old and old.files or {}
			for _, e in ipairs(files.list(dir) or {}) do
				local full = path.join(dir, e.name)
				local kind = e.kind == "link" and files.kind(full) or e.kind
				if kind == "dir" then
					entry.subdirs[#entry.subdirs + 1] = e.name
				elseif kind == "file" then
					local fst = files.stat(full)
					local fkey = stat_key(fst)
					local prev = previous[e.name]
					if prev and prev.stamp == fkey then
						entry.files[e.name] = prev
					else
						local faces = scan_file(full)
						if #faces > 0 then entry.files[e.name] = { stamp = fkey, faces = faces } end
					end
				end
			end
		end
		fresh.dirs[dir] = entry
		for _, name in ipairs(sorted_keys(entry.files)) do
			local file = path.join(dir, name)
			if config:accept_filename(file) then add(file, entry.files[name].faces) end
		end
		for _, sub in ipairs(entry.subdirs) do walk(path.join(dir, sub), cache, fresh, add, visited) end
	end

	local function load_cache()
		local text = opts.cache and opts.cache.read()
		local ok, c = pcall(deserialize, text or "", 1)
		if ok and type(c) == "table" and c.version == CACHE_VERSION then return c end
		return { version = CACHE_VERSION, dirs = {} }
	end

	local database

	-- The system's faces, scanned when first asked for: { faces, by_family }. A
	-- face is { file, index, families, style, weight, width, italic, langs
	-- ({ [tag] = strength: 3 design language, 2 localized name, 1 supported or
	-- charset }), color, format, axes ({ tag, min, default, max }) } with has(cp)
	-- answering coverage; by_family[text.font_names' family_key(name)] is the
	-- faces of a family.
	function M.database()
		if database then return database end
		local cache = load_cache()
		-- The cache as this scan leaves it; changed when a directory was read.
		local fresh = { version = CACHE_VERSION, dirs = {}, changed = false }
		local faces, by_family = {}, {}
		local seen = {}
		local function add(file, records)
			local real = files.realpath(file) or file
			if seen[real] then return end
			seen[real] = true
			for _, r in ipairs(records) do
				local props = { file = file, family = r.families, style = { r.style }, fontformat = r.format,
					scalable = true, color = r.color, variable = #r.axes > 0 }
				if config:accept(props) then
					local langs = {}
					for t, s in r.langs:gmatch("([^,:]+):(%d)") do langs[t] = tonumber(s) end
					local face = setmetatable({
						file = file, index = r.index, families = r.families, style = r.style, weight = r.weight,
						width = r.width, italic = r.italic, langs = langs, color = r.color, format = r.format,
						axes = r.axes, cover = r.cover,
					}, Face)
					faces[#faces + 1] = face
					for _, fam in ipairs(r.families) do
						local k = describe.family_key(fam)
						by_family[k] = by_family[k] or {}
						table.insert(by_family[k], face)
					end
				end
			end
		end
		local visited = {}
		for _, dir in ipairs(config.dirs) do walk(dir, cache, fresh, add, visited) end
		if opts.cache and fresh.changed then
			fresh.changed = nil
			local out = {}
			serialize(fresh, out)
			opts.cache.write(table.concat(out))
		end
		database = { faces = faces, by_family = by_family }
		return database
	end

	local preferences = {}

	-- Families the configuration prefers for sans-serif text in language tag
	-- (BCP 47, or nil): a list of { name, strong }, strong meaning the
	-- configuration binds it strongly (it outranks the language a face is made
	-- for).
	function M.preferred(tag)
		local key = tag or ""
		local p = preferences[key]
		if p then return p end
		p = {}
		local fc_lang = tag and fontconfig_lang(tag)
		local pattern, bindings = config:substitute({ family = { "sans-serif" }, lang = fc_lang and { fc_lang } or nil })
		local bound = bindings and bindings.family or {}
		for i, name in ipairs(pattern.family or {}) do p[#p + 1] = { name, bound[i] ~= "weak" } end
		preferences[key] = p
		return p
	end

	return M
end
