-- Where the icon of a program is, on a desktop that follows freedesktop.org: from what the program says of itself to its desktop entry (Desktop Entry Specification 1.5, the
-- key Icon) and from there to a file of the icon folders (Icon Theme Specification 0.13).
--
--   icon_files.new({ data_folders, list, read_file, kind }) -> Icons
--     data_folders: $XDG_DATA_HOME and those of $XDG_DATA_DIRS, the first wins. list(path) -> the names in a folder, or nil. read_file(path) -> its content, or nil.
--       kind(path) -> "file", "dir" or nil
--   Icons.find(names) -> the path of a PNG or SVG file, or nil. names: icon: an icon's name or a path, if the program says one. ids: what its desktop entry may be
--     called, without ".desktop", the likeliest first, such as its application id and the name of its program file
--     Asked once per set of names: what was found, or not, is remembered
--   Icons.entry_name(ids) -> the Name of the desktop entry, or nil
--
-- Only the theme "hicolor" is looked through, where programs install their own icons, and "pixmaps": a theme of the desktop that redraws an icon isn't asked, as which
-- theme is in use is a setting of each desktop. Of the sizes that are there, the smallest of at least WANTED pixels is taken, a scalable one before a smaller one.
local entries = require("programs.desktop_entry")

local M = {}

--: Options = {
--:   data_folders = List(String),
--:   list = Function({ String }, { Optional(List(String)) }),
--:   read_file = Function({ String }, { Optional(String) }),
--:   kind = Function({ String }, { Optional(String) }),
--: }
--: Names = {
--:   icon = Optional(String),
--:   ids = List(String),
--: }
--: Icons = {
--:   find = Function({ Names }, { Optional(String) }),
--:   entry_name = Function({ List(String) }, { Optional(String) }),
--: }

-- Pixels: a tile shows it at 32 logical pixels, on a screen of up to twice the density.
local WANTED = 64
local ENDINGS = { ".png", ".svg" } --: is(ENDINGS, List(String))

function M.new(o)
	--: is(o, Options)
	-- By the path of a theme's folder: its folders of sizes, the best first.
	local sizes = {} --: is(sizes, Map(String, List(String)))
	local found, entry_of = {}, {} --: is(found, Map(String, String)); is(entry_of, Map(String, Map(String, String)))

	local function sizes_in(theme)
		--: is(theme, String)
		local known = sizes[theme]
		if known then return known end
		local all, rank = {}, {} --: is(all, List(String)); is(rank, Map(String, Number))
		for _, name in ipairs(o.list(theme) or {}) do
			local side = tonumber(name:match("^(%d+)x%d+"))
			-- A scalable one is as good as the wanted size; a larger one is better the nearer it is; a smaller one comes after all of those.
			local worth = name == "scalable" and 0.5 or side and (side >= WANTED and side - WANTED or 1e6 + WANTED - side) or nil
			if worth then all[#all + 1], rank[name] = name, worth end
		end
		table.sort(all, function(a, b) return (rank[a] or 0) < (rank[b] or 0) end)
		sizes[theme] = all
		return all
	end
	--: is_function(sizes_in, { String }, { List(String) })
	local function entry(id)
		--: is(id, String)
		local known = entry_of[id]
		if known then return known end
		local keys = {} --: is(keys, Map(String, String))
		-- A slash would lead out of the folder.
		if id ~= "" and not id:find("/", 1, true) then
			for _, folder in ipairs(o.data_folders) do
				local text = o.read_file(folder .. "/applications/" .. id .. ".desktop")
				if text then
					keys = entries.read(text)
					break
				end
			end
		end
		entry_of[id] = keys
		return keys
	end
	--: is_function(entry, { String }, { Map(String, String) })
	local function file_of(name)
		--: is(name, String)
		if name:sub(1, 1) == "/" then return o.kind(name) == "file" and name or nil end
		if name == "" or name:find("/", 1, true) then return nil end
		for _, folder in ipairs(o.data_folders) do
			local theme = folder .. "/icons/hicolor"
			for _, size in ipairs(sizes_in(theme)) do
				for _, ending in ipairs(ENDINGS) do
					local path = theme .. "/" .. size .. "/apps/" .. name .. ending
					if o.kind(path) == "file" then return path end
				end
			end
		end
		for _, folder in ipairs(o.data_folders) do
			for _, ending in ipairs(ENDINGS) do
				local path = folder .. "/pixmaps/" .. name .. ending
				if o.kind(path) == "file" then return path end
			end
		end
		return nil
	end
	--: is_function(file_of, { String }, { Optional(String) })

	local own = { find = function(names)
		local sign = (names.icon or "") .. "\n" .. table.concat(names.ids, "\n")
		local known = found[sign]
		if known then return known ~= "" and known or nil end
		local tried = {} --: is(tried, List(String))
		if names.icon then tried[#tried + 1] = names.icon end
		for _, id in ipairs(names.ids) do
			local icon = entry(id).Icon
			if icon then tried[#tried + 1] = icon end
		end
		for _, id in ipairs(names.ids) do tried[#tried + 1] = id end
		local path = nil --: is(path, Optional(String))
		for _, name in ipairs(tried) do
			path = file_of(name)
			if path then break end
		end
		found[sign] = path or ""
		return path
	end, entry_name = function(ids)
		for _, id in ipairs(ids) do
			local name = entry(id).Name
			if name and name ~= "" then return name end
		end
		return nil
	end } --: is(own, Icons)
	return own
end
--: is_function(M.new, { Options }, { Icons })

return M
