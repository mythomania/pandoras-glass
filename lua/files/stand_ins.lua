-- What a stand-in (files.own_places) has of the folder that it stands for, and how what is only in it gets back there.
--
--   stand_ins.new(files, view) -> StandIns; files: files.on_disk's Files; view: bind.memory's
--   StandIns:
--     fill_stand_in(folder, stand_in, begins): gives a new stand-in what can be read in the folder, and notes there how both were then. begins: files.own_places'. has_marks(stand_in): whether that was done
--     changes_since(folder, stand_in) -> FolderChanges: what is another than it was then
--       all_names(): of all files in either, and of those that were there then, sorted. was_in_both(name): in both then
--       is_folder_changed(name): somebody else changed, made or removed it in the folder. What an earlier attempt has already taken over from the stand-in isn't
--       is_stand_in_changed(name): it was changed, made or removed in the stand-in. A link that is as it was isn't
--       now_equal(name): the folder has it as the stand-in does from now on. keep_marks(): keeps that, so that the next attempt goes on from there
--       comes(name, mark): it's about to be put into the folder, where it will have this mark. For what won't have the same bytes there, so that it's known also if this ends right after
--     copy_safely(from, to, coming) -> true, or nil and why: whole and on the disk when it returns, else what was at `to` is still there. from: links are followed. coming(mark) (optional): called right before
--       the new file gets its name. write_safely(bytes, to, coming): the same with this content
--     mark_at(path): another one for whatever was changed, replaced or removed, and the same after a file only got another name; nil if there's no file
--     is_same_file(one, other): two files with the same bytes. first_free(path) -> the path, or with a number before its ending, where nothing is
--     take_files(folder, stand_in) -> true, or nil and why: for a folder of files that are the person's. Nothing in the folder is replaced or removed: where both have another file of one name, that of the
--       stand-in gets a free one. renamed_in(folder) -> those, ever: { [path in the stand-in] = path in the folder }
--     remove_stand_in(stand_in): with all that is in it, but not what a link leads to. It's gone at once: of one that is only half there, it would seem as if the person had deleted the rest
local json = require("web.json")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local paths = require("path")
local values = require("web.values")

--: BeginsWith = Function({ String }, { OneOf("copy", "link", "nothing") })
--: FolderChanges = { all_names = Function({}, { List(String) }), was_in_both = Function({ String }, { Boolean }), is_folder_changed = Function({ String }, { Boolean }), is_stand_in_changed = Function({ String }, { Boolean }),
--:     now_equal = Function({ String }, {}), comes = Function({ String, String }, {}), keep_marks = Function({}, {}) }
--: StandInMarks = { folder_mark = Optional(String), stand_in_mark = Optional(String), coming_mark = Optional(String) }
--: BeforeNaming = Function({ String }, {})
--: StandIns = { fill_stand_in = Function({ String, String, BeginsWith }, {}), has_marks = Function({ String }, { Boolean }), changes_since = Function({ String, String }, { FolderChanges }),
--:     copy_safely = Function({ String, String, Optional(BeforeNaming) }, { Optional(Boolean), Optional(String) }), write_safely = Function({ String, String, Optional(BeforeNaming) }, { Optional(Boolean), Optional(String) }),
--:     mark_at = Function({ String }, { Optional(String) }), is_same_file = Function({ String, String }, { Boolean }), first_free = Function({ String }, { String }),
--:     take_files = Function({ String, String }, { Optional(Boolean), Optional(String) }), renamed_in = Function({ String }, { Map(String, String) }), remove_stand_in = Function({ String }, {}) }

local M = {}

local PIECE = 2 ^ 20
-- Of the stand-in itself: the marks.
local NOTE = ".begun"
-- What got another name when it was put into the folder, by its path in the stand-in: whoever still has that path is led on by it.
local RENAMED = ".renamed"
-- Begins the name of a copy that isn't whole yet. A person's file can have any other name, so nothing else is passed over.
local TAKING = ".everything-taking-"

function M.new(files, view)
	--: is(files, on_disk.Files); is(view, Function({ String }, { memories.View }))
	local function mark_of(path)
		--: is(path, String)
		local there = files.status(path)
		if not there or there.kind ~= "file" and there.kind ~= "link" then return nil end
		return ("%s %.0f %.0f.%09.0f %.0f"):format(there.kind, there.size, there.mtime, there.mtime_ns, there.number)
	end
	--: is_function(mark_of, { String }, { Optional(String) })
	-- fill(file) -> why it can't be written, or nil
	local function made(to, fill, coming)
		--: is(to, String); is(fill, Function({ on_disk.File }, { Optional(String) })); is(coming, Optional(BeforeNaming))
		local ok, trouble = files.make_private(paths.dirname(to))
		if not ok then return nil, trouble end
		-- One that an attempt left which was cut off.
		local folder, last = to:match("^(.*/)([^/]*)$")
		local new = (folder or "") .. TAKING .. (last or to)
		files.remove(new)
		local written, reason = files.create(new)
		if written and not reason then reason = fill(written) end
		if written and not reason then
			local is_kept, unkept = written:sync()
			if not is_kept then reason = unkept or "it can't be written" end
		end
		if written then written:close() end
		if written and not reason then
			if coming then coming(mark_of(new) or "") end
			local is_named, unnamed = files.rename(new, to)
			if is_named then return files.sync_dir(paths.dirname(to)) end
			reason = unnamed
		end
		files.remove(new)
		return nil, reason or "it can't be written"
	end
	--: is_function(made, { String, Function({ on_disk.File }, { Optional(String) }), Optional(BeforeNaming) }, { Optional(Boolean), Optional(String) })
	local function copied(from, to, coming)
		--: is(from, String); is(to, String); is(coming, Optional(BeforeNaming))
		local read, why = files.open(from)
		if not read then return nil, why end
		local size, at = read:size() or 0, 0
		local ok, trouble = made(to, function(file)
			while at < size do
				local bytes, unread = read:bytes(at, math.min(PIECE, size - at))
				if not bytes or bytes:size() == 0 then return unread or from .. " can't be read as a whole" end
				local is_written, full = file:write(bytes)
				if not is_written then return full or "it can't be written" end
				at = at + bytes:size()
			end
			return nil
		end, coming)
		read:close()
		return ok, trouble
	end
	--: is_function(copied, { String, String, Optional(BeforeNaming) }, { Optional(Boolean), Optional(String) })
	local function is_same_file(one, other)
		--: is(one, String); is(other, String)
		local first, second = files.open(one), files.open(other)
		local size = first and first:size()
		local is_so, at = first ~= nil and second ~= nil and size ~= nil and size == second:size(), 0
		while first and second and size and is_so and at < size do
			local count = math.min(PIECE, size - at)
			local a, b = first:bytes(at, count), second:bytes(at, count)
			is_so = a ~= nil and b ~= nil and a:size() == count and b:size() == count and a:text(0, count) == b:text(0, count)
			at = at + count
		end
		if first then first:close() end
		if second then second:close() end
		return is_so
	end
	--: is_function(is_same_file, { String, String }, { Boolean })
	-- Calls each(name, kind) for all that isn't a folder, and into(name) for folders, before what is in them.
	local function walk(path, inside, each, into)
		--: is(path, String); is(inside, String); is(each, Function({ String, String }, {})); is(into, Function({ String }, {}))
		for _, one in ipairs(files.list(path) or {}) do
			local name = inside .. one.name
			local there = files.status(path .. "/" .. one.name)
			if not there or one.name:sub(1, #TAKING) == TAKING or inside == "" and (one.name == NOTE or one.name == RENAMED) then continue end
			if there.kind == "dir" then
				into(name)
				walk(path .. "/" .. one.name, name .. "/", each, into)
			elseif there.kind ~= "other" then each(name, there.kind) end
		end
	end
	--: is_function(walk, { String, String, Function({ String, String }, {}), Function({ String }, {}) }, {})
	local function write_marks(stand_in, marks)
		--: is(stand_in, String); is(marks, Map(String, StandInMarks))
		local fields = {} --: is(fields, Map(String, json.Json))
		for name, one in pairs(marks) do fields[name] = { is = "list", items = { one.folder_mark or "", one.stand_in_mark or "", one.coming_mark or "" } } end
		-- A name can be any bytes. It isn't to be there half, but it needs no waiting for a disk.
		return files.replace_file(stand_in .. "/" .. NOTE, json.write_any({ is = "object", fields = fields }), true) == true
	end
	--: is_function(write_marks, { String, Map(String, StandInMarks) }, { Boolean })
	local function read_marks(stand_in)
		--: is(stand_in, String)
		local out = {} --: is(out, Map(String, StandInMarks))
		local text = files.read_file(stand_in .. "/" .. NOTE)
		attempt(function()
			for name, one in pairs(values.fields(json.read_any(text or ""))) do
				local two = values.items(one)
				local folder, own, coming = values.text(two[1]), values.text(two[2]), values.text(two[3])
				out[name] = { folder_mark = folder ~= "" and folder or nil, stand_in_mark = own ~= "" and own or nil, coming_mark = coming ~= "" and coming or nil }
			end
			return true
		end)
		return out
	end
	--: is_function(read_marks, { String }, { Map(String, StandInMarks) })
	local function remove_tree(path)
		--: is(path, String)
		for _, one in ipairs(files.list(path) or {}) do
			local own = path .. "/" .. one.name
			local there = files.status(own)
			if there and there.kind == "dir" then remove_tree(own) else files.remove(own) end
		end
		files.remove_dir(path)
	end
	--: is_function(remove_tree, { String }, {})
	local function numbered(path, number)
		--: is(path, String); is(number, Number)
		local before, ending = path:match("^(.*[^/])(%.[^./]*)$")
		return (before or path) .. " " .. ("%d"):format(number) .. (ending or "")
	end
	--: is_function(numbered, { String, Number }, { String })
	local function first_free(path)
		--: is(path, String)
		local number, now = 1, path
		while not files.is_free(now) do
			number = number + 1
			now = numbered(path, number)
		end
		return now
	end
	--: is_function(first_free, { String }, { String })
	local function renamed_in(folder)
		--: is(folder, String)
		local out = {} --: is(out, Map(String, String))
		local text = files.read_file(folder .. "/" .. RENAMED)
		if text then attempt(function()
			for from, to in pairs(values.fields(json.read_any(text))) do out[from] = values.text(to) end
			return true
		end) end
		return out
	end
	--: is_function(renamed_in, { String }, { Map(String, String) })

	local own = { copy_safely = copied, mark_at = mark_of, write_safely = function(bytes, to, coming)
		return made(to, function(file)
			local ok, why = file:write(view(bytes))
			return not ok and (why or "it can't be written") or nil
		end, coming)
	end, is_same_file = is_same_file, first_free = first_free, remove_stand_in = function(stand_in)
		local gone = stand_in .. ".gone"
		-- Of a removal that was cut off.
		remove_tree(gone)
		if files.rename(stand_in, gone) then remove_tree(gone) end
	end, has_marks = function(stand_in) return files.kind(stand_in .. "/" .. NOTE) ~= nil end, fill_stand_in = function(folder, stand_in, begins)
		local marks = {} --: is(marks, Map(String, StandInMarks))
		walk(folder, "", function(name, kind)
			local how, source, target = begins(name), folder .. "/" .. name, stand_in .. "/" .. name
			-- As it is before it's read: what is changed meanwhile is another then.
			local mark = mark_of(source)
			if how == "nothing" or not mark then return end
			local is_there
			if how == "link" then is_there = files.make_link(source, target) else is_there = kind == "file" and copied(source, target) end
			if is_there then marks[name] = { folder_mark = mark, stand_in_mark = mark_of(target), coming_mark = nil } end
		end, function(name) if begins(name) ~= "nothing" then files.make_private(stand_in .. "/" .. name) end end)
		-- A database without the log that belongs to it isn't what it was. What isn't noted here counts as unknown, so nothing in the folder is taken for older.
		for name in pairs(marks) do
			local log = name .. "-wal"
			if mark_of(folder .. "/" .. log) and not marks[log] and begins(log) ~= "nothing" then
				files.remove(stand_in .. "/" .. name)
				marks[name] = nil
			end
		end
		if write_marks(stand_in, marks) then return end
		-- What is typed from now on needs the room more, and without the note nobody would find it later.
		for name in pairs(marks) do files.remove(stand_in .. "/" .. name) end
		write_marks(stand_in, {})
	end, changes_since = function(folder, stand_in)
		local marks = read_marks(stand_in)
		local compared = { all_names = function()
			local has, out = {}, {} --: is(has, Set(String)); is(out, List(String))
			local function add(name) if not has[name] then has[name], out[#out + 1] = true, name end end
			for name in pairs(marks) do add(name) end
			for _, root in ipairs({ folder, stand_in }) do walk(root, "", add, function() end) end
			table.sort(out)
			return out
		end, was_in_both = function(name) 
			local one = marks[name]
			return one ~= nil and one.folder_mark ~= nil and one.stand_in_mark ~= nil
		end, is_folder_changed = function(name)
			local one, now = marks[name], mark_of(folder .. "/" .. name)
			if (one and one.folder_mark) == now or one and now and one.coming_mark == now then return false end
			local mine = mark_of(stand_in .. "/" .. name)
			if not now then return mine ~= nil end
			return not mine or not is_same_file(folder .. "/" .. name, stand_in .. "/" .. name)
		end, is_stand_in_changed = function(name) return (marks[name] and marks[name].stand_in_mark) ~= mark_of(stand_in .. "/" .. name) end, now_equal = function(name)
			local now, mine = mark_of(folder .. "/" .. name), mark_of(stand_in .. "/" .. name)
			marks[name] = (now or mine) and { folder_mark = now, stand_in_mark = mine, coming_mark = nil } or nil
		end, comes = function(name, mark)
			local one = marks[name] or { folder_mark = nil, stand_in_mark = nil, coming_mark = nil } --: is(one, StandInMarks)
			marks[name], one.coming_mark = one, mark
			write_marks(stand_in, marks)
		end, keep_marks = function() write_marks(stand_in, marks) end } --: is(compared, FolderChanges)
		return compared
	end, renamed_in = renamed_in, take_files = function(folder, stand_in)
		local renamed, trouble, is_another = renamed_in(folder), nil, false --: is(trouble, Optional(String)); is(is_another, Boolean)
		walk(stand_in, "", function(name, kind)
			-- A link was there from the beginning, or leads somewhere where nothing is lost.
			if trouble or kind ~= "file" then return end
			local from, to = stand_in .. "/" .. name, folder .. "/" .. name
			-- An attempt before can have given it that name already.
			local number, wanted, is_there = 1, to, false
			while not is_there and not files.is_free(to) do
				is_there = is_same_file(from, to)
				if not is_there then number, to = number + 1, numbered(wanted, number + 1) end
			end
			local now = to ~= wanted and to or nil
			if renamed[from] ~= now then renamed[from], is_another = now, true end
			if is_there then return end
			local ok, why = copied(from, to)
			if not ok then trouble = why or "it can't be written" end
		end, function(name) if not trouble and files.is_free(folder .. "/" .. name) then files.make_private(folder .. "/" .. name) end end)
		if not trouble and is_another then
			local fields = {} --: is(fields, Map(String, json.Json))
			for from, to in pairs(renamed) do fields[from] = to end
			local ok, why = files.replace_file(folder .. "/" .. RENAMED, json.write_any({ is = "object", fields = fields }))
			if not ok then trouble = why or "it can't be written" end
		end
		if trouble then return nil, trouble end
		return true
	end } --: is(own, StandIns)
	return own
end
--: is_function(M.new, { on_disk.Files, Function({ String }, { memories.View }) }, { StandIns })

return M
