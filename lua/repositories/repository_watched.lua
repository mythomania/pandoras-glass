-- From lua/repositories/repository.lua. Made by tools/watched/write.lua: don't change it here.
local repository = require("repositories.repository")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local FileThen_originals = weak_map() --: is(FileThen_originals, Map(repository.FileThen, repository.FileThen))
local Version_originals = weak_map() --: is(Version_originals, Map(repository.Version, repository.Version))
local NamedVersion_originals = weak_map() --: is(NamedVersion_originals, Map(repository.NamedVersion, repository.NamedVersion))
local Conflict_originals = weak_map() --: is(Conflict_originals, Map(repository.Conflict, repository.Conflict))
local Conflicted_originals = weak_map() --: is(Conflicted_originals, Map(repository.Conflicted, repository.Conflicted))
local Branch_originals = weak_map() --: is(Branch_originals, Map(repository.Branch, repository.Branch))
local Branches_originals = weak_map() --: is(Branches_originals, Map(repository.Branches, repository.Branches))
local NeedsLogin_originals = weak_map() --: is(NeedsLogin_originals, Map(repository.NeedsLogin, repository.NeedsLogin))
local Source_originals = weak_map() --: is(Source_originals, Map(repository.Source, repository.Source))
local Sources_originals = weak_map() --: is(Sources_originals, Map(repository.Sources, repository.Sources))
local Repository_originals = weak_map() --: is(Repository_originals, Map(repository.Repository, repository.Repository))

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Line)
		return "Line { text = " .. watching.text(watcher, "Line.text").describe(value.text) .. ", author_name = " .. watching.text(watcher, "Line.author_name").describe(value.author_name) .. ", saved_at_unix_seconds = " .. watching.number.describe(value.saved_at_unix_seconds) .. ", description = " .. watching.text(watcher, "Line.description").describe(value.description) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(repository.Line) })

function kinds.FileThen(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.FileThen)
		return "FileThen { path = " .. watching.text(watcher, "FileThen.path").describe(value.path) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.FileThen)
		return FileThen_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.FileThen)
		local function on() return describe(value) end
		local wrapped = {
			path = value.path,
			read = watching.called(watcher, on, "read", value.read, watching.text(watcher, "FileThen.read")),
			list_lines = value.list_lines and watching.called(watcher, on, "list_lines", value.list_lines, watching.list(kinds.Line(watcher))) or nil,
		} --: is(wrapped, repository.FileThen)
		FileThen_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.FileThen, { Watcher }, { watching.Kind(repository.FileThen) })

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Change)
		return "Change { path = " .. watching.text(watcher, "Change.path").describe(value.path) .. ", before = " .. watching.optional(kinds.FileThen(watcher)).describe(value.before) .. ", after = " .. watching.optional(kinds.FileThen(watcher)).describe(value.after) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Change)
		return { path = value.path, before = watching.optional(kinds.FileThen(watcher)).unwrap(value.before), after = watching.optional(kinds.FileThen(watcher)).unwrap(value.after) }
	end, wrap = function(value)
		--: is(value, repository.Change)
		return {
			path = value.path,
			before = watching.optional(kinds.FileThen(watcher)).wrap(value.before),
			after = watching.optional(kinds.FileThen(watcher)).wrap(value.after),
		}
	end }
end
--: is_function(kinds.Change, { Watcher }, { watching.Kind(repository.Change) })

function kinds.Version(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Version)
		return "Version { description = " .. watching.text(watcher, "Version.description").describe(value.description) .. ", author_name = " .. watching.text(watcher, "Version.author_name").describe(value.author_name) .. ", saved_at_unix_seconds = " .. watching.number.describe(value.saved_at_unix_seconds) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Version)
		return Version_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Version)
		local function on() return describe(value) end
		local wrapped = {
			description = value.description,
			author_name = value.author_name,
			saved_at_unix_seconds = value.saved_at_unix_seconds,
			bring_back = watching.called_with(watcher, on, "bring_back", value.bring_back, watching.text(watcher, "Version.bring_back"), kinds.Version(watcher)),
			list_files = watching.called(watcher, on, "list_files", value.list_files, watching.part(watcher, on, "list_files's list_more", kinds.FileThen(watcher))),
			list_changes_since = watching.called_with(watcher, on, "list_changes_since", value.list_changes_since, kinds.Version(watcher), watching.list(kinds.Change(watcher))),
			add_name = value.add_name and watching.called_with(watcher, on, "add_name", value.add_name, watching.text(watcher, "Version.add_name"), watching.nothing) or nil,
		} --: is(wrapped, repository.Version)
		Version_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Version, { Watcher }, { watching.Kind(repository.Version) })

function kinds.NamedVersion(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.NamedVersion)
		return "NamedVersion { name = " .. watching.text(watcher, "NamedVersion.name").describe(value.name) .. ", version = " .. kinds.Version(watcher).describe(value.version) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.NamedVersion)
		return NamedVersion_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.NamedVersion)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			version = kinds.Version(watcher).wrap(value.version),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		} --: is(wrapped, repository.NamedVersion)
		NamedVersion_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NamedVersion, { Watcher }, { watching.Kind(repository.NamedVersion) })

function kinds.SomeToSave(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.SomeToSave)
		return "SomeToSave { description = " .. watching.text(watcher, "SomeToSave.description").describe(value.description) .. ", changes = " .. watching.list(kinds.Change(watcher)).describe(value.changes) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.SomeToSave)
		return { description = value.description, changes = watching.list(kinds.Change(watcher)).unwrap(value.changes) }
	end, wrap = function(value)
		--: is(value, repository.SomeToSave)
		return {
			description = value.description,
			changes = watching.list(kinds.Change(watcher)).wrap(value.changes),
		}
	end }
end
--: is_function(kinds.SomeToSave, { Watcher }, { watching.Kind(repository.SomeToSave) })

function kinds.PartToSave(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.PartToSave)
		return "PartToSave { change = " .. kinds.Change(watcher).describe(value.change) .. ", content = " .. watching.optional(watching.text(watcher, "PartToSave.content")).describe(value.content) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.PartToSave)
		return { change = kinds.Change(watcher).unwrap(value.change), content = value.content }
	end, wrap = function(value)
		--: is(value, repository.PartToSave)
		return {
			change = kinds.Change(watcher).wrap(value.change),
			content = value.content,
		}
	end }
end
--: is_function(kinds.PartToSave, { Watcher }, { watching.Kind(repository.PartToSave) })

function kinds.PartsToSave(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.PartsToSave)
		return "PartsToSave { description = " .. watching.text(watcher, "PartsToSave.description").describe(value.description) .. ", parts = " .. watching.list(kinds.PartToSave(watcher)).describe(value.parts) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.PartsToSave)
		return { description = value.description, parts = watching.list(kinds.PartToSave(watcher)).unwrap(value.parts) }
	end, wrap = function(value)
		--: is(value, repository.PartsToSave)
		return {
			description = value.description,
			parts = watching.list(kinds.PartToSave(watcher)).wrap(value.parts),
		}
	end }
end
--: is_function(kinds.PartsToSave, { Watcher }, { watching.Kind(repository.PartsToSave) })

function kinds.Conflict(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Conflict)
		return "Conflict { path = " .. watching.text(watcher, "Conflict.path").describe(value.path) .. ", before = " .. watching.optional(kinds.FileThen(watcher)).describe(value.before) .. ", ours = " .. watching.optional(kinds.FileThen(watcher)).describe(value.ours) .. ", theirs = " .. watching.optional(kinds.FileThen(watcher)).describe(value.theirs) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Conflict)
		return Conflict_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Conflict)
		local function on() return describe(value) end
		local wrapped = {
			path = value.path,
			before = watching.optional(kinds.FileThen(watcher)).wrap(value.before),
			ours = watching.optional(kinds.FileThen(watcher)).wrap(value.ours),
			theirs = watching.optional(kinds.FileThen(watcher)).wrap(value.theirs),
			settle = watching.called_with(watcher, on, "settle", value.settle, watching.text(watcher, "Conflict.settle"), watching.nothing),
			settle_by_removing = watching.called(watcher, on, "settle_by_removing", value.settle_by_removing, watching.nothing),
		} --: is(wrapped, repository.Conflict)
		Conflict_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Conflict, { Watcher }, { watching.Kind(repository.Conflict) })

function kinds.Conflicted(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Conflicted)
		return "Conflicted { conflicts = " .. watching.list(kinds.Conflict(watcher)).describe(value.conflicts) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Conflicted)
		return Conflicted_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Conflicted)
		local function on() return describe(value) end
		local wrapped = {
			is = "conflicted",
			conflicts = watching.list(kinds.Conflict(watcher)).wrap(value.conflicts),
			finish = watching.called_with(watcher, on, "finish", value.finish, watching.text(watcher, "Conflicted.finish"), kinds.Version(watcher)),
			give_up = value.give_up and watching.called(watcher, on, "give_up", value.give_up, watching.nothing) or nil,
		} --: is(wrapped, repository.Conflicted)
		Conflicted_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Conflicted, { Watcher }, { watching.Kind(repository.Conflicted) })

function kinds.MergedVersion(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.MergedVersion)
		return "MergedVersion { version = " .. kinds.Version(watcher).describe(value.version) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.MergedVersion)
		return { is = "merged", version = kinds.Version(watcher).unwrap(value.version) }
	end, wrap = function(value)
		--: is(value, repository.MergedVersion)
		return {
			is = "merged",
			version = kinds.Version(watcher).wrap(value.version),
		}
	end }
end
--: is_function(kinds.MergedVersion, { Watcher }, { watching.Kind(repository.MergedVersion) })

function kinds.NothingNew(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "NothingNew"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NothingNew, { Watcher }, { watching.Kind(repository.NothingNew) })

function kinds.Merged(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).describe(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).describe(value)
		else return kinds.Conflicted(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).wrap(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).wrap(value)
		else return kinds.Conflicted(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).unwrap(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).unwrap(value)
		else return kinds.Conflicted(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Merged, { Watcher }, { watching.Kind(repository.Merged) })

function kinds.Branch(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Branch)
		return "Branch { name = " .. watching.text(watcher, "Branch.name").describe(value.name) .. ", is_current = " .. watching.boolean.describe(value.is_current) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Branch)
		return Branch_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Branch)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			is_current = value.is_current,
			list_versions = watching.called(watcher, on, "list_versions", value.list_versions, watching.part(watcher, on, "list_versions's list_more", kinds.Version(watcher))),
			merge = watching.called_with(watcher, on, "merge", value.merge, watching.text(watcher, "Branch.merge"), kinds.Merged(watcher)),
			switch_to = value.switch_to and watching.called(watcher, on, "switch_to", value.switch_to, watching.nothing) or nil,
			remove = value.remove and watching.called(watcher, on, "remove", value.remove, watching.nothing) or nil,
		} --: is(wrapped, repository.Branch)
		Branch_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Branch, { Watcher }, { watching.Kind(repository.Branch) })

function kinds.Branches(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Branches"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Branches)
		return Branches_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Branches)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Branch(watcher))),
			add = watching.called_with(watcher, on, "add", value.add, watching.text(watcher, "Branches.add"), kinds.Branch(watcher)),
		} --: is(wrapped, repository.Branches)
		Branches_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Branches, { Watcher }, { watching.Kind(repository.Branches) })

function kinds.GotAll(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "GotAll"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.GotAll, { Watcher }, { watching.Kind(repository.GotAll) })

function kinds.NeedsLogin(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.NeedsLogin)
		return "NeedsLogin { for_what = " .. watching.text(watcher, "NeedsLogin.for_what").describe(value.for_what) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.NeedsLogin)
		return NeedsLogin_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.NeedsLogin)
		local function on() return describe(value) end
		local wrapped = {
			is = "needs login",
			for_what = value.for_what,
			go_on = watching.called_with(watcher, on, "go_on", value.go_on, watching.login(watcher), kinds.Got(watcher)),
		} --: is(wrapped, repository.NeedsLogin)
		NeedsLogin_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.NeedsLogin, { Watcher }, { watching.Kind(repository.NeedsLogin) })

function kinds.Got(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, repository.Got)
		if value.is == "done" then return kinds.GotAll(watcher).describe(value)
		else return kinds.NeedsLogin(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, repository.Got)
		if value.is == "done" then return kinds.GotAll(watcher).wrap(value)
		else return kinds.NeedsLogin(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, repository.Got)
		if value.is == "done" then return kinds.GotAll(watcher).unwrap(value)
		else return kinds.NeedsLogin(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Got, { Watcher }, { watching.Kind(repository.Got) })

function kinds.Source(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Source)
		return "Source { name = " .. watching.text(watcher, "Source.name").describe(value.name) .. ", address = " .. watching.text(watcher, "Source.address").describe(value.address) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Source)
		return Source_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Source)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			address = value.address,
			get_versions = watching.called(watcher, on, "get_versions", value.get_versions, kinds.Got(watcher)),
			send_versions = watching.called(watcher, on, "send_versions", value.send_versions, kinds.Got(watcher)),
			remove = value.remove and watching.called(watcher, on, "remove", value.remove, watching.nothing) or nil,
		} --: is(wrapped, repository.Source)
		Source_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Source, { Watcher }, { watching.Kind(repository.Source) })

function kinds.NewSource(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.NewSource)
		return "NewSource { name = " .. watching.text(watcher, "NewSource.name").describe(value.name) .. ", address = " .. watching.text(watcher, "NewSource.address").describe(value.address) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NewSource, { Watcher }, { watching.Kind(repository.NewSource) })

function kinds.Sources(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Sources"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Sources)
		return Sources_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Sources)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Source(watcher))),
			add = value.add and watching.called_with(watcher, on, "add", value.add, kinds.NewSource(watcher), kinds.Source(watcher)) or nil,
		} --: is(wrapped, repository.Sources)
		Sources_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Sources, { Watcher }, { watching.Kind(repository.Sources) })

function kinds.Repository(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Repository)
		return "Repository { is_seen_by_others = " .. watching.boolean.describe(value.is_seen_by_others) .. ", branches = " .. watching.optional(kinds.Branches(watcher)).describe(value.branches) .. ", sources = " .. watching.optional(kinds.Sources(watcher)).describe(value.sources) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Repository)
		return Repository_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Repository)
		local function on() return describe(value) end
		local wrapped = {
			is_seen_by_others = value.is_seen_by_others,
			list_versions = watching.called(watcher, on, "list_versions", value.list_versions, watching.part(watcher, on, "list_versions's list_more", kinds.Version(watcher))),
			list_unsaved = watching.called(watcher, on, "list_unsaved", value.list_unsaved, watching.list(kinds.Change(watcher))),
			list_open_merges = watching.called(watcher, on, "list_open_merges", value.list_open_merges, watching.list(kinds.Conflicted(watcher))),
			save_version = watching.called_with(watcher, on, "save_version", value.save_version, watching.text(watcher, "Repository.save_version"), kinds.Version(watcher)),
			save_some = watching.called_with(watcher, on, "save_some", value.save_some, kinds.SomeToSave(watcher), kinds.Version(watcher)),
			save_parts = value.save_parts and watching.called_with(watcher, on, "save_parts", value.save_parts, kinds.PartsToSave(watcher), kinds.Version(watcher)) or nil,
			take_in_what_others_saved = value.take_in_what_others_saved and watching.called(watcher, on, "take_in_what_others_saved", value.take_in_what_others_saved, kinds.Merged(watcher)) or nil,
			undo_last = value.undo_last and watching.called(watcher, on, "undo_last", value.undo_last, watching.nothing) or nil,
			list_names = value.list_names and watching.called(watcher, on, "list_names", value.list_names, watching.list(kinds.NamedVersion(watcher))) or nil,
			branches = watching.optional(kinds.Branches(watcher)).wrap(value.branches),
			sources = watching.optional(kinds.Sources(watcher)).wrap(value.sources),
		} --: is(wrapped, repository.Repository)
		Repository_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Repository, { Watcher }, { watching.Kind(repository.Repository) })

function M.Repository(value, watcher)
	--: is(value, repository.Repository)
	--: is(watcher, Watcher)
	return kinds.Repository(watcher).wrap(value)
end
--: is_function(M.Repository, { repository.Repository, Watcher }, { repository.Repository })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
