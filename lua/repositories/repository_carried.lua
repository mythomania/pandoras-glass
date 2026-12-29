-- From lua/repositories/repository.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local repository = require("repositories.repository")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "07e32354"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local FileThen_of = weak.create() --: is(FileThen_of, weak.Weak(carried.Entry, repository.FileThen))
local FileThen_at = weak.create() --: is(FileThen_at, weak.Weak(repository.FileThen, String))
local Version_of = weak.create() --: is(Version_of, weak.Weak(carried.Entry, repository.Version))
local Version_at = weak.create() --: is(Version_at, weak.Weak(repository.Version, String))
local NamedVersion_of = weak.create() --: is(NamedVersion_of, weak.Weak(carried.Entry, repository.NamedVersion))
local NamedVersion_at = weak.create() --: is(NamedVersion_at, weak.Weak(repository.NamedVersion, String))
local Conflict_of = weak.create() --: is(Conflict_of, weak.Weak(carried.Entry, repository.Conflict))
local Conflict_at = weak.create() --: is(Conflict_at, weak.Weak(repository.Conflict, String))
local Conflicted_of = weak.create() --: is(Conflicted_of, weak.Weak(carried.Entry, repository.Conflicted))
local Conflicted_at = weak.create() --: is(Conflicted_at, weak.Weak(repository.Conflicted, String))
local Branch_of = weak.create() --: is(Branch_of, weak.Weak(carried.Entry, repository.Branch))
local Branch_at = weak.create() --: is(Branch_at, weak.Weak(repository.Branch, String))
local Branches_of = weak.create() --: is(Branches_of, weak.Weak(carried.Entry, repository.Branches))
local Branches_at = weak.create() --: is(Branches_at, weak.Weak(repository.Branches, String))
local NeedsLogin_of = weak.create() --: is(NeedsLogin_of, weak.Weak(carried.Entry, repository.NeedsLogin))
local NeedsLogin_at = weak.create() --: is(NeedsLogin_at, weak.Weak(repository.NeedsLogin, String))
local Source_of = weak.create() --: is(Source_of, weak.Weak(carried.Entry, repository.Source))
local Source_at = weak.create() --: is(Source_at, weak.Weak(repository.Source, String))
local Sources_of = weak.create() --: is(Sources_of, weak.Weak(carried.Entry, repository.Sources))
local Sources_at = weak.create() --: is(Sources_at, weak.Weak(repository.Sources, String))
local Repository_of = weak.create() --: is(Repository_of, weak.Weak(carried.Entry, repository.Repository))
local Repository_at = weak.create() --: is(Repository_at, weak.Weak(repository.Repository, String))

function M.Line(_)
	local function write(value, way)
		--: is(value, repository.Line)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("author_name", carried.text.write(value.author_name, way .. "/author_name")), carried.field("saved_at_unix_seconds", carried.number.write(value.saved_at_unix_seconds, way .. "/saved_at_unix_seconds")), carried.field("description", carried.content.write(value.description, way .. "/description")) }) .. "}"
	end
	--: is_function(write, { repository.Line, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.content.read(f.text), author_name = carried.text.read(f.author_name), saved_at_unix_seconds = carried.number.read(f.saved_at_unix_seconds), description = carried.content.read(f.description) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Line })
	local function key() return nil end
	--: is_function(key, { repository.Line }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Line, { carried.Side }, { carried.Carried(repository.Line) })

function M.FileThen(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.FileThen)
		--: is(way, String)
		local at = FileThen_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, carried.content, own_way, hear)
		end }
		local own_list_lines = value.list_lines
		if own_list_lines then
			calls["list_lines"] = { does = "reads", call = function(_, own_way, hear)
				return carried.give(own_list_lines, carried.list(M.Line(side), side), own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.FileThen", carried.join({ carried.field("path", carried.text.write(value.path, way .. "/path")) }), calls)
		FileThen_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.FileThen, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and FileThen_of.get(entry) or values.wrong("FileThen")
		end
		local can = carried.names(f.can)
		local own = {
			path = carried.text.read(f.path),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.content, told) end,
			list_lines = can["list_lines"] and function(told) return carried.ask(side, at, "list_lines", "reads", nil, carried.list(M.Line(side), side), told) end or nil,
		} --: is(own, repository.FileThen)
		FileThen_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.FileThen })
	local function key(value)
		--: is(value, repository.FileThen)
		return value.path
	end
	--: is_function(key, { repository.FileThen }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.FileThen, { carried.Side }, { carried.Carried(repository.FileThen) })

function M.Change(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Change)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("path", carried.text.write(value.path, way .. "/path")), carried.field("before", carried.optional(M.FileThen(side)).write(value.before, way .. "/before")), carried.field("after", carried.optional(M.FileThen(side)).write(value.after, way .. "/after")) }) .. "}"
	end
	--: is_function(write, { repository.Change, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { path = carried.text.read(f.path), before = carried.optional(M.FileThen(side)).read(f.before), after = carried.optional(M.FileThen(side)).read(f.after) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Change })
	local function key(value)
		--: is(value, repository.Change)
		return value.path
	end
	--: is_function(key, { repository.Change }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Change, { carried.Side }, { carried.Carried(repository.Change) })

function M.Version(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Version)
		--: is(way, String)
		local at = Version_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_bring_back = value.bring_back
		calls["bring_back"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_bring_back(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_list_files = value.list_files
		calls["list_files"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_files, carried.part(M.FileThen(side), side), own_way, hear)
		end }
		local own_list_changes_since = value.list_changes_since
		calls["list_changes_since"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Version(side).read(given)
			return carried.give(function(told) return own_list_changes_since(own_given, told) end, carried.list(M.Change(side), side), own_way, hear)
		end }
		local own_add_name = value.add_name
		if own_add_name then
			calls["add_name"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_add_name(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Version", carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("description", carried.content.write(value.description, way .. "/description")), carried.field("author_name", carried.text.write(value.author_name, way .. "/author_name")), carried.field("saved_at_unix_seconds", carried.number.write(value.saved_at_unix_seconds, way .. "/saved_at_unix_seconds")) }), calls)
		Version_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Version, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Version_of.get(entry) or values.wrong("Version")
		end
		local can = carried.names(f.can)
		local own = {
			key = carried.text.read(f.key),
			description = carried.content.read(f.description),
			author_name = carried.text.read(f.author_name),
			saved_at_unix_seconds = carried.number.read(f.saved_at_unix_seconds),
			bring_back = function(given, told) return carried.ask(side, at, "bring_back", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			list_files = function(told) return carried.ask(side, at, "list_files", "reads", nil, carried.part(M.FileThen(side), side), told) end,
			list_changes_since = function(given, told) return carried.ask(side, at, "list_changes_since", "reads", M.Version(side).write(given, ""), carried.list(M.Change(side), side), told) end,
			add_name = can["add_name"] and function(given, told) return carried.ask(side, at, "add_name", "changes", carried.text.write(given, ""), carried.nothing, told) end or nil,
		} --: is(own, repository.Version)
		Version_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Version })
	local function key(value)
		--: is(value, repository.Version)
		return value.key
	end
	--: is_function(key, { repository.Version }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Version, { carried.Side }, { carried.Carried(repository.Version) })

function M.NamedVersion(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.NamedVersion)
		--: is(way, String)
		local at = NamedVersion_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove = value.remove
		calls["remove"] = { does = "can repeat", call = function(_, own_way, hear)
			return carried.give(own_remove, carried.nothing, own_way, hear)
		end }
		local entry = side.add(way, "repositories.repository.NamedVersion", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("version", M.Version(side).write(value.version, way .. "/version")) }), calls)
		NamedVersion_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.NamedVersion, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and NamedVersion_of.get(entry) or values.wrong("NamedVersion")
		end
		local own = {
			name = carried.text.read(f.name),
			version = M.Version(side).read(f.version),
			remove = function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end,
		} --: is(own, repository.NamedVersion)
		NamedVersion_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.NamedVersion })
	local function key(value)
		--: is(value, repository.NamedVersion)
		return value.name
	end
	--: is_function(key, { repository.NamedVersion }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NamedVersion, { carried.Side }, { carried.Carried(repository.NamedVersion) })

function M.SomeToSave(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.SomeToSave)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("description", carried.content.write(value.description, way .. "/description")), carried.field("changes", carried.list(M.Change(side), side).write(value.changes, way .. "/changes")) }) .. "}"
	end
	--: is_function(write, { repository.SomeToSave, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { description = carried.content.read(f.description), changes = carried.list(M.Change(side), side).read(f.changes) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.SomeToSave })
	local function key() return nil end
	--: is_function(key, { repository.SomeToSave }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SomeToSave, { carried.Side }, { carried.Carried(repository.SomeToSave) })

function M.PartToSave(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.PartToSave)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("change", M.Change(side).write(value.change, way .. "/change")), carried.field("content", carried.optional(carried.content).write(value.content, way .. "/content")) }) .. "}"
	end
	--: is_function(write, { repository.PartToSave, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { change = M.Change(side).read(f.change), content = carried.optional(carried.content).read(f.content) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.PartToSave })
	local function key() return nil end
	--: is_function(key, { repository.PartToSave }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.PartToSave, { carried.Side }, { carried.Carried(repository.PartToSave) })

function M.PartsToSave(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.PartsToSave)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("description", carried.content.write(value.description, way .. "/description")), carried.field("parts", carried.list(M.PartToSave(side), side).write(value.parts, way .. "/parts")) }) .. "}"
	end
	--: is_function(write, { repository.PartsToSave, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { description = carried.content.read(f.description), parts = carried.list(M.PartToSave(side), side).read(f.parts) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.PartsToSave })
	local function key() return nil end
	--: is_function(key, { repository.PartsToSave }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.PartsToSave, { carried.Side }, { carried.Carried(repository.PartsToSave) })

function M.Conflict(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Conflict)
		--: is(way, String)
		local at = Conflict_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_settle = value.settle
		calls["settle"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_settle(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_settle_by_removing = value.settle_by_removing
		calls["settle_by_removing"] = { does = "can repeat", call = function(_, own_way, hear)
			return carried.give(own_settle_by_removing, carried.nothing, own_way, hear)
		end }
		local entry = side.add(way, "repositories.repository.Conflict", carried.join({ carried.field("path", carried.text.write(value.path, way .. "/path")), carried.field("before", carried.optional(M.FileThen(side)).write(value.before, way .. "/before")), carried.field("ours", carried.optional(M.FileThen(side)).write(value.ours, way .. "/ours")), carried.field("theirs", carried.optional(M.FileThen(side)).write(value.theirs, way .. "/theirs")) }), calls)
		Conflict_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Conflict, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Conflict_of.get(entry) or values.wrong("Conflict")
		end
		local own = {
			path = carried.text.read(f.path),
			before = carried.optional(M.FileThen(side)).read(f.before),
			ours = carried.optional(M.FileThen(side)).read(f.ours),
			theirs = carried.optional(M.FileThen(side)).read(f.theirs),
			settle = function(given, told) return carried.ask(side, at, "settle", "can repeat", carried.content.write(given, ""), carried.nothing, told) end,
			settle_by_removing = function(told) return carried.ask(side, at, "settle_by_removing", "can repeat", nil, carried.nothing, told) end,
		} --: is(own, repository.Conflict)
		Conflict_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Conflict })
	local function key(value)
		--: is(value, repository.Conflict)
		return value.path
	end
	--: is_function(key, { repository.Conflict }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Conflict, { carried.Side }, { carried.Carried(repository.Conflict) })

function M.Conflicted(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Conflicted)
		--: is(way, String)
		local at = Conflicted_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"conflicted\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_finish = value.finish
		calls["finish"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_finish(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_give_up = value.give_up
		if own_give_up then
			calls["give_up"] = { does = "changes", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_give_up, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Conflicted", carried.join({ carried.field("is", "\"conflicted\""), carried.field("conflicts", carried.list(M.Conflict(side), side).write(value.conflicts, way .. "/conflicts")) }), calls)
		Conflicted_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Conflicted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Conflicted_of.get(entry) or values.wrong("Conflicted")
		end
		local can = carried.names(f.can)
		local own = {
			is = "conflicted",
			conflicts = carried.list(M.Conflict(side), side).read(f.conflicts),
			finish = function(given, told) return carried.ask(side, at, "finish", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			give_up = can["give_up"] and function(told) return carried.ask(side, at, "give_up", "changes", nil, carried.nothing, told) end or nil,
		} --: is(own, repository.Conflicted)
		Conflicted_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Conflicted })
	local function key() return nil end
	--: is_function(key, { repository.Conflicted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Conflicted, { carried.Side }, { carried.Carried(repository.Conflicted) })

function M.MergedVersion(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.MergedVersion)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"merged\""), carried.field("version", M.Version(side).write(value.version, way .. "/version")) }) .. "}"
	end
	--: is_function(write, { repository.MergedVersion, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "merged", version = M.Version(side).read(f.version) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.MergedVersion })
	local function key() return nil end
	--: is_function(key, { repository.MergedVersion }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MergedVersion, { carried.Side }, { carried.Carried(repository.MergedVersion) })

function M.NothingNew(_)
	local function write(_, _)
		return "{" .. carried.join({ carried.field("is", "\"nothing new\"") }) .. "}"
	end
	--: is_function(write, { repository.NothingNew, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		values.fields(value)
		return { is = "nothing new" }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.NothingNew })
	local function key() return nil end
	--: is_function(key, { repository.NothingNew }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NothingNew, { carried.Side }, { carried.Carried(repository.NothingNew) })

function M.Merged(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Merged)
		--: is(way, String)
		if value.is == "merged" then return M.MergedVersion(side).write(value, way) end
		if value.is == "nothing new" then return M.NothingNew(side).write(value, way) end
		return M.Conflicted(side).write(value, way)
	end
	--: is_function(write, { repository.Merged, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "merged" then return M.MergedVersion(side).read(value) end
		if which == "nothing new" then return M.NothingNew(side).read(value) end
		if which == "conflicted" then return M.Conflicted(side).read(value) end
		return values.wrong("Merged")
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Merged })
	local function key(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return M.MergedVersion(side).key(value) end
		if value.is == "nothing new" then return M.NothingNew(side).key(value) end
		return M.Conflicted(side).key(value)
	end
	--: is_function(key, { repository.Merged }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Merged, { carried.Side }, { carried.Carried(repository.Merged) })

function M.Branch(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Branch)
		--: is(way, String)
		local at = Branch_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list_versions = value.list_versions
		calls["list_versions"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_versions, carried.part(M.Version(side), side), own_way, hear)
		end }
		local own_merge = value.merge
		calls["merge"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_merge(own_given, told) end, M.Merged(side), own_way, hear)
		end }
		local own_switch_to = value.switch_to
		if own_switch_to then
			calls["switch_to"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_switch_to, carried.nothing, own_way, hear)
			end }
		end
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Branch", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_current", carried.boolean.write(value.is_current, way .. "/is_current")) }), calls)
		Branch_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Branch, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Branch_of.get(entry) or values.wrong("Branch")
		end
		local can = carried.names(f.can)
		local own = {
			name = carried.text.read(f.name),
			is_current = carried.boolean.read(f.is_current),
			list_versions = function(told) return carried.ask(side, at, "list_versions", "reads", nil, carried.part(M.Version(side), side), told) end,
			merge = function(given, told) return carried.ask(side, at, "merge", "changes", carried.content.write(given, ""), M.Merged(side), told) end,
			switch_to = can["switch_to"] and function(told) return carried.ask(side, at, "switch_to", "can repeat", nil, carried.nothing, told) end or nil,
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, repository.Branch)
		Branch_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Branch })
	local function key(value)
		--: is(value, repository.Branch)
		return value.name
	end
	--: is_function(key, { repository.Branch }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Branch, { carried.Side }, { carried.Carried(repository.Branch) })

function M.Branches(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Branches)
		--: is(way, String)
		local at = Branches_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list = value.list
		calls["list"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list, carried.list(M.Branch(side), side), own_way, hear)
		end }
		local own_add = value.add
		calls["add"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_add(own_given, told) end, M.Branch(side), own_way, hear)
		end }
		local entry = side.add(way, "repositories.repository.Branches", carried.join({  }), calls)
		Branches_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Branches, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Branches_of.get(entry) or values.wrong("Branches")
		end
		local own = {
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.list(M.Branch(side), side), told) end,
			add = function(given, told) return carried.ask(side, at, "add", "changes", carried.text.write(given, ""), M.Branch(side), told) end,
		} --: is(own, repository.Branches)
		Branches_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Branches })
	local function key() return nil end
	--: is_function(key, { repository.Branches }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Branches, { carried.Side }, { carried.Carried(repository.Branches) })

function M.GotAll(_)
	local function write(_, _)
		return "{" .. carried.join({ carried.field("is", "\"done\"") }) .. "}"
	end
	--: is_function(write, { repository.GotAll, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		values.fields(value)
		return { is = "done" }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.GotAll })
	local function key() return nil end
	--: is_function(key, { repository.GotAll }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.GotAll, { carried.Side }, { carried.Carried(repository.GotAll) })

function M.NeedsLogin(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.NeedsLogin)
		--: is(way, String)
		local at = NeedsLogin_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"needs login\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_go_on = value.go_on
		calls["go_on"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.login.read(given)
			return carried.give(function(told) return own_go_on(own_given, told) end, M.Got(side), own_way, hear)
		end }
		local entry = side.add(way, "repositories.repository.NeedsLogin", carried.join({ carried.field("is", "\"needs login\""), carried.field("for_what", carried.text.write(value.for_what, way .. "/for_what")) }), calls)
		NeedsLogin_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.NeedsLogin, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and NeedsLogin_of.get(entry) or values.wrong("NeedsLogin")
		end
		local own = {
			is = "needs login",
			for_what = carried.text.read(f.for_what),
			go_on = function(given, told) return carried.ask(side, at, "go_on", "changes", carried.login.write(given, ""), M.Got(side), told) end,
		} --: is(own, repository.NeedsLogin)
		NeedsLogin_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.NeedsLogin })
	local function key() return nil end
	--: is_function(key, { repository.NeedsLogin }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NeedsLogin, { carried.Side }, { carried.Carried(repository.NeedsLogin) })

function M.Got(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Got)
		--: is(way, String)
		if value.is == "done" then return M.GotAll(side).write(value, way) end
		return M.NeedsLogin(side).write(value, way)
	end
	--: is_function(write, { repository.Got, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "done" then return M.GotAll(side).read(value) end
		if which == "needs login" then return M.NeedsLogin(side).read(value) end
		return values.wrong("Got")
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Got })
	local function key(value)
		--: is(value, repository.Got)
		if value.is == "done" then return M.GotAll(side).key(value) end
		return M.NeedsLogin(side).key(value)
	end
	--: is_function(key, { repository.Got }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Got, { carried.Side }, { carried.Carried(repository.Got) })

function M.Source(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Source)
		--: is(way, String)
		local at = Source_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_get_versions = value.get_versions
		calls["get_versions"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_get_versions, M.Got(side), own_way, hear)
		end }
		local own_send_versions = value.send_versions
		calls["send_versions"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_send_versions, M.Got(side), own_way, hear)
		end }
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Source", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("address", carried.text.write(value.address, way .. "/address")) }), calls)
		Source_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Source, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Source_of.get(entry) or values.wrong("Source")
		end
		local can = carried.names(f.can)
		local own = {
			name = carried.text.read(f.name),
			address = carried.text.read(f.address),
			get_versions = function(told) return carried.ask(side, at, "get_versions", "changes", nil, M.Got(side), told) end,
			send_versions = function(told) return carried.ask(side, at, "send_versions", "changes", nil, M.Got(side), told) end,
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, repository.Source)
		Source_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Source })
	local function key(value)
		--: is(value, repository.Source)
		return value.name
	end
	--: is_function(key, { repository.Source }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Source, { carried.Side }, { carried.Carried(repository.Source) })

function M.NewSource(_)
	local function write(value, way)
		--: is(value, repository.NewSource)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	--: is_function(write, { repository.NewSource, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), address = carried.text.read(f.address) }
	end
	--: is_function(read, { Optional(json.Json) }, { repository.NewSource })
	local function key() return nil end
	--: is_function(key, { repository.NewSource }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewSource, { carried.Side }, { carried.Carried(repository.NewSource) })

function M.Sources(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Sources)
		--: is(way, String)
		local at = Sources_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list = value.list
		calls["list"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list, carried.list(M.Source(side), side), own_way, hear)
		end }
		local own_add = value.add
		if own_add then
			calls["add"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewSource(side).read(given)
				return carried.give(function(told) return own_add(own_given, told) end, M.Source(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Sources", carried.join({  }), calls)
		Sources_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Sources, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Sources_of.get(entry) or values.wrong("Sources")
		end
		local can = carried.names(f.can)
		local own = {
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.list(M.Source(side), side), told) end,
			add = can["add"] and function(given, told) return carried.ask(side, at, "add", "changes", M.NewSource(side).write(given, ""), M.Source(side), told) end or nil,
		} --: is(own, repository.Sources)
		Sources_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Sources })
	local function key() return nil end
	--: is_function(key, { repository.Sources }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Sources, { carried.Side }, { carried.Carried(repository.Sources) })

function M.Repository(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, repository.Repository)
		--: is(way, String)
		local at = Repository_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list_versions = value.list_versions
		calls["list_versions"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_versions, carried.part(M.Version(side), side), own_way, hear)
		end }
		local own_list_unsaved = value.list_unsaved
		calls["list_unsaved"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_unsaved, carried.list(M.Change(side), side), own_way, hear)
		end }
		local own_list_open_merges = value.list_open_merges
		calls["list_open_merges"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_open_merges, carried.list(M.Conflicted(side), side), own_way, hear)
		end }
		local own_save_version = value.save_version
		calls["save_version"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_save_version(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_save_some = value.save_some
		calls["save_some"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.SomeToSave(side).read(given)
			return carried.give(function(told) return own_save_some(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_save_parts = value.save_parts
		if own_save_parts then
			calls["save_parts"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.PartsToSave(side).read(given)
				return carried.give(function(told) return own_save_parts(own_given, told) end, M.Version(side), own_way, hear)
			end }
		end
		local own_take_in_what_others_saved = value.take_in_what_others_saved
		if own_take_in_what_others_saved then
			calls["take_in_what_others_saved"] = { does = "changes", call = function(_, own_way, hear)
				return carried.give(own_take_in_what_others_saved, M.Merged(side), own_way, hear)
			end }
		end
		local own_undo_last = value.undo_last
		if own_undo_last then
			calls["undo_last"] = { does = "changes", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_undo_last, carried.nothing, own_way, hear)
			end }
		end
		local own_list_names = value.list_names
		if own_list_names then
			calls["list_names"] = { does = "reads", call = function(_, own_way, hear)
				return carried.give(own_list_names, carried.list(M.NamedVersion(side), side), own_way, hear)
			end }
		end
		local entry = side.add(way, "repositories.repository.Repository", carried.join({ carried.field("is_seen_by_others", carried.boolean.write(value.is_seen_by_others, way .. "/is_seen_by_others")), carried.field("branches", carried.optional(M.Branches(side)).write(value.branches, way .. "/branches")), carried.field("sources", carried.optional(M.Sources(side)).write(value.sources, way .. "/sources")) }), calls)
		Repository_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { repository.Repository, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Repository_of.get(entry) or values.wrong("Repository")
		end
		local can = carried.names(f.can)
		local own = {
			is_seen_by_others = carried.boolean.read(f.is_seen_by_others),
			list_versions = function(told) return carried.ask(side, at, "list_versions", "reads", nil, carried.part(M.Version(side), side), told) end,
			list_unsaved = function(told) return carried.ask(side, at, "list_unsaved", "reads", nil, carried.list(M.Change(side), side), told) end,
			list_open_merges = function(told) return carried.ask(side, at, "list_open_merges", "reads", nil, carried.list(M.Conflicted(side), side), told) end,
			save_version = function(given, told) return carried.ask(side, at, "save_version", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			save_some = function(given, told) return carried.ask(side, at, "save_some", "changes", M.SomeToSave(side).write(given, ""), M.Version(side), told) end,
			save_parts = can["save_parts"] and function(given, told) return carried.ask(side, at, "save_parts", "changes", M.PartsToSave(side).write(given, ""), M.Version(side), told) end or nil,
			take_in_what_others_saved = can["take_in_what_others_saved"] and function(told) return carried.ask(side, at, "take_in_what_others_saved", "changes", nil, M.Merged(side), told) end or nil,
			undo_last = can["undo_last"] and function(told) return carried.ask(side, at, "undo_last", "changes", nil, carried.nothing, told) end or nil,
			list_names = can["list_names"] and function(told) return carried.ask(side, at, "list_names", "reads", nil, carried.list(M.NamedVersion(side), side), told) end or nil,
			branches = carried.optional(M.Branches(side)).read(f.branches),
			sources = carried.optional(M.Sources(side)).read(f.sources),
		} --: is(own, repository.Repository)
		Repository_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { repository.Repository })
	local function key() return nil end
	--: is_function(key, { repository.Repository }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Repository, { carried.Side }, { carried.Carried(repository.Repository) })

return M
