-- Installs font files for the user alone, on Linux: they are copied to a folder that fontconfig searches. It looks at the modification time of the folder itself, so nothing else has to be told.
--
--   installing_fonts.new({ files, home, folder, files_of, path_of }) -> Installing. folder: $XDG_DATA_HOME/fonts, which fontconfig reads unless its configuration was changed. files_of(family, style): the files of the system's fonts with these names
--     path_of(at): the path of a thing on the disk, or nil
--     can(name): whether a file with this name can be installed. Files for the web can't, as most programs don't read them
--     find(path, family, style) -> { own, other, is_other_same }: own: the file in the folder with the same bytes, or nil; other: a file elsewhere with this font, is_other_same: with the same bytes or this file itself
--     free(name): the path that a copy gets. ready(): creates the folder unless it exists: nil, or why it can't be. shown(path): for the user, with "~"
local on_disk = require("files.on_disk")
local path = require("path")
local texts = require("unicode.texts")

local M = {}

--: Found = { own = Optional(String), other = Optional(String), is_other_same = Boolean }
--: Installing = {
--:   folder = String,
--:   path_of = Function({ String }, { Optional(String) }),
--:   can = Function({ String }, { Boolean }),
--:   find = Function({ String, String, String }, { Found }),
--:   free = Function({ String }, { String }),
--:   ready = Function({}, { Optional(String) }),
--:   shown = Function({ String }, { String }),
--: }
--: Options = { files = on_disk.Files, home = String, folder = String, files_of = Function({ String, String }, { List(String) }), path_of = Function({ String }, { Optional(String) }) }

local INSTALLED = { ttf = true, otf = true, ttc = true, otc = true } --: is(INSTALLED, Set(String))
-- Files that are looked at in the folder and those in it, how deep these are, and how much is compared at once.
local MOST_FILES, DEEPEST, PIECE = 20000, 8, 2 ^ 20

function M.new(o)
	--: is(o, Options)
	local files, folder = o.files, o.folder

	local function is_same(one, other, size)
		--: is(one, String); is(other, String); is(size, Number)
		local stat = files.stat(other)
		if not stat or stat.size ~= size then return false end
		local a, b = files.open(one), files.open(other)
		local so, at = a ~= nil and b ~= nil, 0
		while so and a and b and at < size do
			local mine, theirs = a:read(PIECE), b:read(PIECE)
			so = mine ~= nil and mine ~= "" and mine == theirs
			at = at + (mine and #mine or 0)
		end
		if a then a:close() end
		if b then b:close() end
		return so
	end
	--: is_function(is_same, { String, String, Number }, { Boolean })

	local function find_own(from, size)
		--: is(from, String); is(size, Number)
		local count = 0
		local function look(place, depth)
			--: is(place, String); is(depth, Number)
			for _, entry in ipairs(files.list(place) or {}) do
				count = count + 1
				if count > MOST_FILES then return nil end
				local full = path.join(place, entry.name)
				-- Links aren't followed: what they lead to isn't in the folder.
				if entry.kind == "dir" and depth < DEEPEST then
					local found = look(full, depth + 1)
					if found then return found end
				elseif entry.kind == "file" and is_same(from, full, size) then
					return full
				end
			end
			return nil
		end
		--: is_function(look, { String, Number }, { Optional(String) })
		return look(folder, 1)
	end
	--: is_function(find_own, { String, Number }, { Optional(String) })

	local own = { folder = folder, path_of = o.path_of, can = function(name)
		local ending = name:match("%.([^.]+)$")
		return ending ~= nil and INSTALLED[texts.fold(ending)] == true
	end, find = function(from, family, style)
		local stat = files.stat(from)
		local found = { own = stat and find_own(from, stat.size) or nil, other = nil, is_other_same = false } --: is(found, Found)
		local real = files.realpath(from)
		for _, one in ipairs(o.files_of(family, style)) do
			if one ~= found.own and not texts.starts(one, folder .. "/") and files.kind(one) == "file" then
				local same = files.realpath(one) == real or stat ~= nil and is_same(from, one, stat.size)
				if same or not found.other then found.other, found.is_other_same = one, same end
				if same then break end
			end
		end
		return found
	end, free = function(name)
		-- As everything.doing numbers them.
		local stem, ending = name:match("^(.+)(%.[^.]+)$")
		local free, number = name, 1
		while not files.is_free(path.join(folder, free)) and number < MOST_FILES do
			number = number + 1
			free = (stem or name) .. " " .. ("%d"):format(number) .. (ending or "")
		end
		return path.join(folder, free)
	end, ready = function()
		if files.kind(folder) == "dir" then return nil end
		local ok, why = files.make_private(folder)
		return not ok and (why or "the folder can't be created") or nil
	end, shown = function(one)
		if texts.starts(one, o.home .. "/") then return "~" .. one:sub(#o.home + 1) end
		return files.shown(one)
	end } --: is(own, Installing)
	return own
end
--: is_function(M.new, { Options }, { Installing })

return M
