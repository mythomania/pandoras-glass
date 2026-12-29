-- From lua/repositories/repository.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local repository = require("repositories.repository")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Branch.merge", "Conflict.settle", "Conflicted.finish", "FileThen.read", "Line.description", "Line.text", "PartToSave.content", "PartsToSave.description", "Repository.save_version", "SomeToSave.description", "Version.bring_back", "Version.description")
--: Line = { text = watching.Content, author_name = String, saved_at_unix_seconds = Number, description = watching.Content }
--: Version = { key = String, description = watching.Content, author_name = String, saved_at_unix_seconds = Number, bring_back = Function({ results.Content(String), results.Told(repository.Version) }, { results.Running }), list_files = Function({ results.Told(results.Part(repository.FileThen)) }, { results.Running }), list_changes_since = Function({ repository.Version, results.Told(List(repository.Change)) }, { results.Running }), add_name = Optional(Function({ String, results.Told(results.Nothing) }, { results.Running })) }
--: NamedVersion = { name = String, version = Version, remove = Function({ results.Told(results.Nothing) }, { results.Running }) }
--: SomeToSave = { description = watching.Content, changes = List(repository.Change) }
--: PartToSave = { change = repository.Change, content = Optional(watching.Content) }
--: PartsToSave = { description = watching.Content, parts = List(PartToSave) }
--: MergedVersion = { is = "merged", version = Version }
--: Merged = OneOf(MergedVersion, repository.NothingNew, repository.Conflicted)
--: FileThen_read = { does = "repository.FileThen.read", on = repository.FileThen, result = Optional(results.Result(watching.Content)) }
--: FileThen_list_lines = { does = "repository.FileThen.list_lines", on = repository.FileThen, result = Optional(results.Result(List(Line))) }
--: Version_bring_back = { does = "repository.Version.bring_back", on = Version, given = watching.Content, result = Optional(results.Result(Version)) }
--: Version_list_files = { does = "repository.Version.list_files", on = Version, part = Number, result = Optional(results.Result(watching.SomeOf(repository.FileThen))) }
--: Version_list_changes_since = { does = "repository.Version.list_changes_since", on = Version, given = Version, result = Optional(results.Result(List(repository.Change))) }
--: Version_add_name = { does = "repository.Version.add_name", on = Version, given = String, result = Optional(results.Result(results.Nothing)) }
--: NamedVersion_remove = { does = "repository.NamedVersion.remove", on = NamedVersion, result = Optional(results.Result(results.Nothing)) }
--: Conflict_settle = { does = "repository.Conflict.settle", on = repository.Conflict, given = watching.Content, result = Optional(results.Result(results.Nothing)) }
--: Conflict_settle_by_removing = { does = "repository.Conflict.settle_by_removing", on = repository.Conflict, result = Optional(results.Result(results.Nothing)) }
--: Conflicted_finish = { does = "repository.Conflicted.finish", on = repository.Conflicted, given = watching.Content, result = Optional(results.Result(Version)) }
--: Conflicted_give_up = { does = "repository.Conflicted.give_up", on = repository.Conflicted, result = Optional(results.Result(results.Nothing)) }
--: Branch_list_versions = { does = "repository.Branch.list_versions", on = repository.Branch, part = Number, result = Optional(results.Result(watching.SomeOf(Version))) }
--: Branch_merge = { does = "repository.Branch.merge", on = repository.Branch, given = watching.Content, result = Optional(results.Result(Merged)) }
--: Branch_switch_to = { does = "repository.Branch.switch_to", on = repository.Branch, result = Optional(results.Result(results.Nothing)) }
--: Branch_remove = { does = "repository.Branch.remove", on = repository.Branch, result = Optional(results.Result(results.Nothing)) }
--: Branches_list = { does = "repository.Branches.list", on = repository.Branches, result = Optional(results.Result(List(repository.Branch))) }
--: Branches_add = { does = "repository.Branches.add", on = repository.Branches, given = String, result = Optional(results.Result(repository.Branch)) }
--: NeedsLogin_go_on = { does = "repository.NeedsLogin.go_on", on = repository.NeedsLogin, given = watching.SeenLogin, result = Optional(results.Result(repository.Got)) }
--: Source_get_versions = { does = "repository.Source.get_versions", on = repository.Source, result = Optional(results.Result(repository.Got)) }
--: Source_send_versions = { does = "repository.Source.send_versions", on = repository.Source, result = Optional(results.Result(repository.Got)) }
--: Source_remove = { does = "repository.Source.remove", on = repository.Source, result = Optional(results.Result(results.Nothing)) }
--: Sources_list = { does = "repository.Sources.list", on = repository.Sources, result = Optional(results.Result(List(repository.Source))) }
--: Sources_add = { does = "repository.Sources.add", on = repository.Sources, given = repository.NewSource, result = Optional(results.Result(repository.Source)) }
--: Repository_list_versions = { does = "repository.Repository.list_versions", on = repository.Repository, part = Number, result = Optional(results.Result(watching.SomeOf(Version))) }
--: Repository_list_unsaved = { does = "repository.Repository.list_unsaved", on = repository.Repository, result = Optional(results.Result(List(repository.Change))) }
--: Repository_list_open_merges = { does = "repository.Repository.list_open_merges", on = repository.Repository, result = Optional(results.Result(List(repository.Conflicted))) }
--: Repository_save_version = { does = "repository.Repository.save_version", on = repository.Repository, given = watching.Content, result = Optional(results.Result(Version)) }
--: Repository_save_some = { does = "repository.Repository.save_some", on = repository.Repository, given = SomeToSave, result = Optional(results.Result(Version)) }
--: Repository_save_parts = { does = "repository.Repository.save_parts", on = repository.Repository, given = PartsToSave, result = Optional(results.Result(Version)) }
--: Repository_take_in_what_others_saved = { does = "repository.Repository.take_in_what_others_saved", on = repository.Repository, result = Optional(results.Result(Merged)) }
--: Repository_undo_last = { does = "repository.Repository.undo_last", on = repository.Repository, result = Optional(results.Result(results.Nothing)) }
--: Repository_list_names = { does = "repository.Repository.list_names", on = repository.Repository, result = Optional(results.Result(List(NamedVersion))) }
--: Call = OneOf(FileThen_read, FileThen_list_lines, Version_bring_back, Version_list_files, Version_list_changes_since, Version_add_name, NamedVersion_remove, Conflict_settle, Conflict_settle_by_removing, Conflicted_finish, Conflicted_give_up, Branch_list_versions, Branch_merge, Branch_switch_to, Branch_remove, Branches_list, Branches_add, NeedsLogin_go_on, Source_get_versions, Source_send_versions, Source_remove, Sources_list, Sources_add, Repository_list_versions, Repository_list_unsaved, Repository_list_open_merges, Repository_save_version, Repository_save_some, Repository_save_parts, Repository_take_in_what_others_saved, Repository_undo_last, Repository_list_names)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { FileThen = Optional(Function({ repository.FileThen }, {})), Version = Optional(Function({ Version }, {})), NamedVersion = Optional(Function({ NamedVersion }, {})), Conflict = Optional(Function({ repository.Conflict }, {})), Conflicted = Optional(Function({ repository.Conflicted }, {})), Branch = Optional(Function({ repository.Branch }, {})), Branches = Optional(Function({ repository.Branches }, {})), NeedsLogin = Optional(Function({ repository.NeedsLogin }, {})), Source = Optional(Function({ repository.Source }, {})), Sources = Optional(Function({ repository.Sources }, {})), Repository = Optional(Function({ repository.Repository }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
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
local Version_whole = weak_map() --: is(Version_whole, Map(Version, repository.Version))
local NamedVersion_whole = weak_map() --: is(NamedVersion_whole, Map(NamedVersion, repository.NamedVersion))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.Line)
		local own = { text = watching.content(keeps(watcher, "Line.text")).note(value.text), author_name = value.author_name, saved_at_unix_seconds = value.saved_at_unix_seconds, description = watching.content(keeps(watcher, "Line.description")).note(value.description) } --: is(own, Line)
		return own
	end
	--: is_function(note, { repository.Line }, { Line })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(repository.Line, Line) })
function texts.Line(value)
	--: is(value, Line)
	return watching.fields("Line", watching.field("text", watching.content_text(value.text)) .. watching.field("author_name", watching.quoted(value.author_name)) .. watching.field("saved_at_unix_seconds", watching.number_text(value.saved_at_unix_seconds)) .. watching.field("description", watching.content_text(value.description)))
end

function kinds.FileThen(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.FileThen)
		return FileThen_originals[value] or value
	end
	--: is_function(unwrap, { repository.FileThen }, { repository.FileThen })
	local function wrap(value)
		--: is(value, repository.FileThen)
		local own_read = value.read
		local own_list_lines = value.list_lines
		local kept = {} --: is(kept, List(repository.FileThen))
		local function on() return kept[1] or value end
		local wrapped = {
			path = value.path,
			read = watching.called(own_read, watching.content(keeps(watcher, "FileThen.read")), watcher.began, function(result)
				local call = { does = "repository.FileThen.read", on = on(), result = result } --: is(call, FileThen_read)
				return call
			end),
			list_lines = own_list_lines and watching.called(own_list_lines, watching.list(kinds.Line(watcher)), watcher.began, function(result)
				local call = { does = "repository.FileThen.list_lines", on = on(), result = result } --: is(call, FileThen_list_lines)
				return call
			end) or nil,
		} --: is(wrapped, repository.FileThen)
		kept[1] = wrapped
		FileThen_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.FileThen }, { repository.FileThen })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FileThen, { Watcher }, { watching.Kind(repository.FileThen, repository.FileThen) })
function texts.FileThen(value)
	--: is(value, repository.FileThen)
	return watching.fields("FileThen", watching.field("path", watching.quoted(value.path)))
end
function walks.FileThen(value, visitor)
	--: is(value, repository.FileThen)
	--: is(visitor, Visitor)
	local take = visitor.FileThen
	if take then take(value) end
end

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Change)
		return { path = value.path, before = watching.optional(kinds.FileThen(watcher)).unwrap(value.before), after = watching.optional(kinds.FileThen(watcher)).unwrap(value.after) }
	end
	--: is_function(unwrap, { repository.Change }, { repository.Change })
	local function wrap(value)
		--: is(value, repository.Change)
		return {
			path = value.path,
			before = watching.optional(kinds.FileThen(watcher)).wrap(value.before),
			after = watching.optional(kinds.FileThen(watcher)).wrap(value.after),
		}
	end
	--: is_function(wrap, { repository.Change }, { repository.Change })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Change, { Watcher }, { watching.Kind(repository.Change, repository.Change) })
function texts.Change(value)
	--: is(value, repository.Change)
	return watching.fields("Change", watching.field("path", watching.quoted(value.path)) .. watching.field("before", watching.optional_text(texts.FileThen)(value.before)) .. watching.field("after", watching.optional_text(texts.FileThen)(value.after)))
end
function walks.Change(value, visitor)
	--: is(value, repository.Change)
	--: is(visitor, Visitor)
	watching.walk_optional(walks.FileThen)(value.before, visitor)
	watching.walk_optional(walks.FileThen)(value.after, visitor)
end

function kinds.Version(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.Version)
		local own = { key = value.key, description = watching.content(keeps(watcher, "Version.description")).note(value.description), author_name = value.author_name, saved_at_unix_seconds = value.saved_at_unix_seconds, bring_back = value.bring_back, list_files = value.list_files, list_changes_since = value.list_changes_since, add_name = value.add_name } --: is(own, Version)
		if keeps(watcher, "Version.description") then Version_whole[own] = value end
		return own
	end
	--: is_function(note, { repository.Version }, { Version })
	local function unwrap(value)
		--: is(value, repository.Version)
		return Version_originals[value] or value
	end
	--: is_function(unwrap, { repository.Version }, { repository.Version })
	local function wrap(value)
		--: is(value, repository.Version)
		local own_bring_back = value.bring_back
		local own_list_files = value.list_files
		local own_list_changes_since = value.list_changes_since
		local own_add_name = value.add_name
		local kept = {} --: is(kept, List(repository.Version))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			description = value.description,
			author_name = value.author_name,
			saved_at_unix_seconds = value.saved_at_unix_seconds,
			bring_back = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Version.bring_back")).note(given)
			return watching.called(function(own_told) return own_bring_back(watching.content(keeps(watcher, "Version.bring_back")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Version.bring_back", on = on(), given = given_noted, result = result } --: is(call, Version_bring_back)
				return call
			end)(told)
		end,
			list_files = watching.listed(own_list_files, kinds.FileThen(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Version.list_files", on = on(), part = part, result = result } --: is(call, Version_list_files)
				return call
			end, 1),
			list_changes_since = function(given, told)
			local given_noted = kinds.Version(watcher).note(given)
			return watching.called(function(own_told) return own_list_changes_since(kinds.Version(watcher).unwrap(given), own_told) end, watching.list(kinds.Change(watcher)), watcher.began, function(result)
				local call = { does = "repository.Version.list_changes_since", on = on(), given = given_noted, result = result } --: is(call, Version_list_changes_since)
				return call
			end)(told)
		end,
			add_name = own_add_name and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_name(watching.text.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Version.add_name", on = on(), given = given_noted, result = result } --: is(call, Version_add_name)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, repository.Version)
		kept[1] = wrapped
		Version_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Version }, { repository.Version })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Version, { Watcher }, { watching.Kind(repository.Version, Version) })
function texts.Version(value)
	--: is(value, Version)
	return watching.fields("Version", watching.field("key", watching.quoted(value.key)) .. watching.field("description", watching.content_text(value.description)) .. watching.field("author_name", watching.quoted(value.author_name)) .. watching.field("saved_at_unix_seconds", watching.number_text(value.saved_at_unix_seconds)))
end
function walks.Version(value, visitor)
	--: is(value, Version)
	--: is(visitor, Visitor)
	local take = visitor.Version
	if take then take(value) end
end

function kinds.NamedVersion(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.NamedVersion)
		local own = { name = value.name, version = kinds.Version(watcher).note(value.version), remove = value.remove } --: is(own, NamedVersion)
		if keeps(watcher, "Version.description") then NamedVersion_whole[own] = value end
		return own
	end
	--: is_function(note, { repository.NamedVersion }, { NamedVersion })
	local function unwrap(value)
		--: is(value, repository.NamedVersion)
		return NamedVersion_originals[value] or value
	end
	--: is_function(unwrap, { repository.NamedVersion }, { repository.NamedVersion })
	local function wrap(value)
		--: is(value, repository.NamedVersion)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.NamedVersion))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			name = value.name,
			version = kinds.Version(watcher).wrap(value.version),
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.NamedVersion.remove", on = on(), result = result } --: is(call, NamedVersion_remove)
				return call
			end),
		} --: is(wrapped, repository.NamedVersion)
		kept[1] = wrapped
		NamedVersion_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.NamedVersion }, { repository.NamedVersion })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NamedVersion, { Watcher }, { watching.Kind(repository.NamedVersion, NamedVersion) })
function texts.NamedVersion(value)
	--: is(value, NamedVersion)
	return watching.fields("NamedVersion", watching.field("name", watching.quoted(value.name)) .. watching.field("version", texts.Version(value.version)))
end
function walks.NamedVersion(value, visitor)
	--: is(value, NamedVersion)
	--: is(visitor, Visitor)
	local take = visitor.NamedVersion
	if take then take(value) end
	walks.Version(value.version, visitor)
end

function kinds.SomeToSave(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.SomeToSave)
		local own = { description = watching.content(keeps(watcher, "SomeToSave.description")).note(value.description), changes = value.changes } --: is(own, SomeToSave)
		return own
	end
	--: is_function(note, { repository.SomeToSave }, { SomeToSave })
	local function unwrap(value)
		--: is(value, repository.SomeToSave)
		return { description = value.description, changes = watching.list(kinds.Change(watcher)).unwrap(value.changes) }
	end
	--: is_function(unwrap, { repository.SomeToSave }, { repository.SomeToSave })
	local function wrap(value)
		--: is(value, repository.SomeToSave)
		return {
			description = value.description,
			changes = watching.list(kinds.Change(watcher)).wrap(value.changes),
		}
	end
	--: is_function(wrap, { repository.SomeToSave }, { repository.SomeToSave })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.SomeToSave, { Watcher }, { watching.Kind(repository.SomeToSave, SomeToSave) })
function texts.SomeToSave(value)
	--: is(value, SomeToSave)
	return watching.fields("SomeToSave", watching.field("description", watching.content_text(value.description)) .. watching.field("changes", watching.list_text(texts.Change)(value.changes)))
end
function walks.SomeToSave(value, visitor)
	--: is(value, SomeToSave)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Change)(value.changes, visitor)
end

function kinds.PartToSave(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.PartToSave)
		local own = { change = value.change, content = watching.optional(watching.content(keeps(watcher, "PartToSave.content"))).note(value.content) } --: is(own, PartToSave)
		return own
	end
	--: is_function(note, { repository.PartToSave }, { PartToSave })
	local function unwrap(value)
		--: is(value, repository.PartToSave)
		return { change = kinds.Change(watcher).unwrap(value.change), content = value.content }
	end
	--: is_function(unwrap, { repository.PartToSave }, { repository.PartToSave })
	local function wrap(value)
		--: is(value, repository.PartToSave)
		return {
			change = kinds.Change(watcher).wrap(value.change),
			content = value.content,
		}
	end
	--: is_function(wrap, { repository.PartToSave }, { repository.PartToSave })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PartToSave, { Watcher }, { watching.Kind(repository.PartToSave, PartToSave) })
function texts.PartToSave(value)
	--: is(value, PartToSave)
	return watching.fields("PartToSave", watching.field("change", texts.Change(value.change)) .. watching.field("content", watching.optional_text(watching.content_text)(value.content)))
end
function walks.PartToSave(value, visitor)
	--: is(value, PartToSave)
	--: is(visitor, Visitor)
	walks.Change(value.change, visitor)
end

function kinds.PartsToSave(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.PartsToSave)
		local own = { description = watching.content(keeps(watcher, "PartsToSave.description")).note(value.description), parts = watching.list(kinds.PartToSave(watcher)).note(value.parts) } --: is(own, PartsToSave)
		return own
	end
	--: is_function(note, { repository.PartsToSave }, { PartsToSave })
	local function unwrap(value)
		--: is(value, repository.PartsToSave)
		return { description = value.description, parts = watching.list(kinds.PartToSave(watcher)).unwrap(value.parts) }
	end
	--: is_function(unwrap, { repository.PartsToSave }, { repository.PartsToSave })
	local function wrap(value)
		--: is(value, repository.PartsToSave)
		return {
			description = value.description,
			parts = watching.list(kinds.PartToSave(watcher)).wrap(value.parts),
		}
	end
	--: is_function(wrap, { repository.PartsToSave }, { repository.PartsToSave })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.PartsToSave, { Watcher }, { watching.Kind(repository.PartsToSave, PartsToSave) })
function texts.PartsToSave(value)
	--: is(value, PartsToSave)
	return watching.fields("PartsToSave", watching.field("description", watching.content_text(value.description)) .. watching.field("parts", watching.list_text(texts.PartToSave)(value.parts)))
end
function walks.PartsToSave(value, visitor)
	--: is(value, PartsToSave)
	--: is(visitor, Visitor)
	watching.walk_list(walks.PartToSave)(value.parts, visitor)
end

function kinds.Conflict(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Conflict)
		return Conflict_originals[value] or value
	end
	--: is_function(unwrap, { repository.Conflict }, { repository.Conflict })
	local function wrap(value)
		--: is(value, repository.Conflict)
		local own_settle = value.settle
		local own_settle_by_removing = value.settle_by_removing
		local kept = {} --: is(kept, List(repository.Conflict))
		local function on() return kept[1] or value end
		local wrapped = {
			path = value.path,
			before = watching.optional(kinds.FileThen(watcher)).wrap(value.before),
			ours = watching.optional(kinds.FileThen(watcher)).wrap(value.ours),
			theirs = watching.optional(kinds.FileThen(watcher)).wrap(value.theirs),
			settle = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Conflict.settle")).note(given)
			return watching.called(function(own_told) return own_settle(watching.content(keeps(watcher, "Conflict.settle")).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Conflict.settle", on = on(), given = given_noted, result = result } --: is(call, Conflict_settle)
				return call
			end)(told)
		end,
			settle_by_removing = watching.called(own_settle_by_removing, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Conflict.settle_by_removing", on = on(), result = result } --: is(call, Conflict_settle_by_removing)
				return call
			end),
		} --: is(wrapped, repository.Conflict)
		kept[1] = wrapped
		Conflict_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Conflict }, { repository.Conflict })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Conflict, { Watcher }, { watching.Kind(repository.Conflict, repository.Conflict) })
function texts.Conflict(value)
	--: is(value, repository.Conflict)
	return watching.fields("Conflict", watching.field("path", watching.quoted(value.path)) .. watching.field("before", watching.optional_text(texts.FileThen)(value.before)) .. watching.field("ours", watching.optional_text(texts.FileThen)(value.ours)) .. watching.field("theirs", watching.optional_text(texts.FileThen)(value.theirs)))
end
function walks.Conflict(value, visitor)
	--: is(value, repository.Conflict)
	--: is(visitor, Visitor)
	local take = visitor.Conflict
	if take then take(value) end
	watching.walk_optional(walks.FileThen)(value.before, visitor)
	watching.walk_optional(walks.FileThen)(value.ours, visitor)
	watching.walk_optional(walks.FileThen)(value.theirs, visitor)
end

function kinds.Conflicted(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Conflicted)
		return Conflicted_originals[value] or value
	end
	--: is_function(unwrap, { repository.Conflicted }, { repository.Conflicted })
	local function wrap(value)
		--: is(value, repository.Conflicted)
		local own_finish = value.finish
		local own_give_up = value.give_up
		local kept = {} --: is(kept, List(repository.Conflicted))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "conflicted",
			conflicts = watching.list(kinds.Conflict(watcher)).wrap(value.conflicts),
			finish = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Conflicted.finish")).note(given)
			return watching.called(function(own_told) return own_finish(watching.content(keeps(watcher, "Conflicted.finish")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Conflicted.finish", on = on(), given = given_noted, result = result } --: is(call, Conflicted_finish)
				return call
			end)(told)
		end,
			give_up = own_give_up and watching.called(own_give_up, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Conflicted.give_up", on = on(), result = result } --: is(call, Conflicted_give_up)
				return call
			end) or nil,
		} --: is(wrapped, repository.Conflicted)
		kept[1] = wrapped
		Conflicted_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Conflicted }, { repository.Conflicted })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Conflicted, { Watcher }, { watching.Kind(repository.Conflicted, repository.Conflicted) })
function texts.Conflicted(value)
	--: is(value, repository.Conflicted)
	return watching.fields("Conflicted", watching.field("conflicts", watching.list_text(texts.Conflict)(value.conflicts)))
end
function walks.Conflicted(value, visitor)
	--: is(value, repository.Conflicted)
	--: is(visitor, Visitor)
	local take = visitor.Conflicted
	if take then take(value) end
	watching.walk_list(walks.Conflict)(value.conflicts, visitor)
end

function kinds.MergedVersion(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.MergedVersion)
		local own = { is = "merged", version = kinds.Version(watcher).note(value.version) } --: is(own, MergedVersion)
		return own
	end
	--: is_function(note, { repository.MergedVersion }, { MergedVersion })
	local function unwrap(value)
		--: is(value, repository.MergedVersion)
		return { is = "merged", version = kinds.Version(watcher).unwrap(value.version) }
	end
	--: is_function(unwrap, { repository.MergedVersion }, { repository.MergedVersion })
	local function wrap(value)
		--: is(value, repository.MergedVersion)
		return {
			is = "merged",
			version = kinds.Version(watcher).wrap(value.version),
		}
	end
	--: is_function(wrap, { repository.MergedVersion }, { repository.MergedVersion })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.MergedVersion, { Watcher }, { watching.Kind(repository.MergedVersion, MergedVersion) })
function texts.MergedVersion(value)
	--: is(value, MergedVersion)
	return watching.fields("MergedVersion", watching.field("version", texts.Version(value.version)))
end
function walks.MergedVersion(value, visitor)
	--: is(value, MergedVersion)
	--: is(visitor, Visitor)
	walks.Version(value.version, visitor)
end

function kinds.NothingNew(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NothingNew, { Watcher }, { watching.Kind(repository.NothingNew, repository.NothingNew) })
function texts.NothingNew(_)
	--: is(_, repository.NothingNew)
	return "NothingNew"
end

function kinds.Merged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).note(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).note(value)
		else return kinds.Conflicted(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).unwrap(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).unwrap(value)
		else return kinds.Conflicted(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, repository.Merged)
		if value.is == "merged" then return kinds.MergedVersion(watcher).wrap(value)
		elseif value.is == "nothing new" then return kinds.NothingNew(watcher).wrap(value)
		else return kinds.Conflicted(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Merged, { Watcher }, { watching.Kind(repository.Merged, Merged) })
function texts.Merged(value)
	--: is(value, Merged)
		if value.is == "merged" then return texts.MergedVersion(value)
		elseif value.is == "nothing new" then return texts.NothingNew(value)
		else return texts.Conflicted(value) end
end
function walks.Merged(value, visitor)
	--: is(value, Merged)
	--: is(visitor, Visitor)
		if value.is == "merged" then walks.MergedVersion(value, visitor)
		elseif value.is == "nothing new" then return
		else walks.Conflicted(value, visitor) end
end

function kinds.Branch(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Branch)
		return Branch_originals[value] or value
	end
	--: is_function(unwrap, { repository.Branch }, { repository.Branch })
	local function wrap(value)
		--: is(value, repository.Branch)
		local own_list_versions = value.list_versions
		local own_merge = value.merge
		local own_switch_to = value.switch_to
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.Branch))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_current = value.is_current,
			list_versions = watching.listed(own_list_versions, kinds.Version(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Branch.list_versions", on = on(), part = part, result = result } --: is(call, Branch_list_versions)
				return call
			end, 1),
			merge = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Branch.merge")).note(given)
			return watching.called(function(own_told) return own_merge(watching.content(keeps(watcher, "Branch.merge")).unwrap(given), own_told) end, kinds.Merged(watcher), watcher.began, function(result)
				local call = { does = "repository.Branch.merge", on = on(), given = given_noted, result = result } --: is(call, Branch_merge)
				return call
			end)(told)
		end,
			switch_to = own_switch_to and watching.called(own_switch_to, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Branch.switch_to", on = on(), result = result } --: is(call, Branch_switch_to)
				return call
			end) or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Branch.remove", on = on(), result = result } --: is(call, Branch_remove)
				return call
			end) or nil,
		} --: is(wrapped, repository.Branch)
		kept[1] = wrapped
		Branch_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Branch }, { repository.Branch })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Branch, { Watcher }, { watching.Kind(repository.Branch, repository.Branch) })
function texts.Branch(value)
	--: is(value, repository.Branch)
	return watching.fields("Branch", watching.field("name", watching.quoted(value.name)) .. watching.field("is_current", watching.boolean_text(value.is_current)))
end
function walks.Branch(value, visitor)
	--: is(value, repository.Branch)
	--: is(visitor, Visitor)
	local take = visitor.Branch
	if take then take(value) end
end

function kinds.Branches(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Branches)
		return Branches_originals[value] or value
	end
	--: is_function(unwrap, { repository.Branches }, { repository.Branches })
	local function wrap(value)
		--: is(value, repository.Branches)
		local own_list = value.list
		local own_add = value.add
		local kept = {} --: is(kept, List(repository.Branches))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Branch(watcher)), watcher.began, function(result)
				local call = { does = "repository.Branches.list", on = on(), result = result } --: is(call, Branches_list)
				return call
			end),
			add = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add(watching.text.unwrap(given), own_told) end, kinds.Branch(watcher), watcher.began, function(result)
				local call = { does = "repository.Branches.add", on = on(), given = given_noted, result = result } --: is(call, Branches_add)
				return call
			end)(told)
		end,
		} --: is(wrapped, repository.Branches)
		kept[1] = wrapped
		Branches_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Branches }, { repository.Branches })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Branches, { Watcher }, { watching.Kind(repository.Branches, repository.Branches) })
function texts.Branches(_)
	--: is(_, repository.Branches)
	return "Branches"
end
function walks.Branches(value, visitor)
	--: is(value, repository.Branches)
	--: is(visitor, Visitor)
	local take = visitor.Branches
	if take then take(value) end
end

function kinds.GotAll(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.GotAll, { Watcher }, { watching.Kind(repository.GotAll, repository.GotAll) })
function texts.GotAll(_)
	--: is(_, repository.GotAll)
	return "GotAll"
end

function kinds.NeedsLogin(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.NeedsLogin)
		return NeedsLogin_originals[value] or value
	end
	--: is_function(unwrap, { repository.NeedsLogin }, { repository.NeedsLogin })
	local function wrap(value)
		--: is(value, repository.NeedsLogin)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(repository.NeedsLogin))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "needs login",
			for_what = value.for_what,
			go_on = function(given, told)
			local given_noted = watching.login.note(given)
			return watching.called(function(own_told) return own_go_on(watching.login.unwrap(given), own_told) end, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.NeedsLogin.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsLogin_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, repository.NeedsLogin)
		kept[1] = wrapped
		NeedsLogin_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.NeedsLogin }, { repository.NeedsLogin })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NeedsLogin, { Watcher }, { watching.Kind(repository.NeedsLogin, repository.NeedsLogin) })
function texts.NeedsLogin(value)
	--: is(value, repository.NeedsLogin)
	return watching.fields("NeedsLogin", watching.field("for_what", watching.quoted(value.for_what)))
end
function walks.NeedsLogin(value, visitor)
	--: is(value, repository.NeedsLogin)
	--: is(visitor, Visitor)
	local take = visitor.NeedsLogin
	if take then take(value) end
end

function kinds.Got(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Got)
		if value.is == "done" then return kinds.GotAll(watcher).unwrap(value)
		else return kinds.NeedsLogin(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, repository.Got)
		if value.is == "done" then return kinds.GotAll(watcher).wrap(value)
		else return kinds.NeedsLogin(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Got, { Watcher }, { watching.Kind(repository.Got, repository.Got) })
function texts.Got(value)
	--: is(value, repository.Got)
		if value.is == "done" then return texts.GotAll(value)
		else return texts.NeedsLogin(value) end
end
function walks.Got(value, visitor)
	--: is(value, repository.Got)
	--: is(visitor, Visitor)
		if value.is == "done" then return
		else walks.NeedsLogin(value, visitor) end
end

function kinds.Source(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Source)
		return Source_originals[value] or value
	end
	--: is_function(unwrap, { repository.Source }, { repository.Source })
	local function wrap(value)
		--: is(value, repository.Source)
		local own_get_versions = value.get_versions
		local own_send_versions = value.send_versions
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.Source))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			address = value.address,
			get_versions = watching.called(own_get_versions, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.Source.get_versions", on = on(), result = result } --: is(call, Source_get_versions)
				return call
			end),
			send_versions = watching.called(own_send_versions, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.Source.send_versions", on = on(), result = result } --: is(call, Source_send_versions)
				return call
			end),
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Source.remove", on = on(), result = result } --: is(call, Source_remove)
				return call
			end) or nil,
		} --: is(wrapped, repository.Source)
		kept[1] = wrapped
		Source_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Source }, { repository.Source })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Source, { Watcher }, { watching.Kind(repository.Source, repository.Source) })
function texts.Source(value)
	--: is(value, repository.Source)
	return watching.fields("Source", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)))
end
function walks.Source(value, visitor)
	--: is(value, repository.Source)
	--: is(visitor, Visitor)
	local take = visitor.Source
	if take then take(value) end
end

function kinds.NewSource(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewSource, { Watcher }, { watching.Kind(repository.NewSource, repository.NewSource) })
function texts.NewSource(value)
	--: is(value, repository.NewSource)
	return watching.fields("NewSource", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)))
end

function kinds.Sources(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Sources)
		return Sources_originals[value] or value
	end
	--: is_function(unwrap, { repository.Sources }, { repository.Sources })
	local function wrap(value)
		--: is(value, repository.Sources)
		local own_list = value.list
		local own_add = value.add
		local kept = {} --: is(kept, List(repository.Sources))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Source(watcher)), watcher.began, function(result)
				local call = { does = "repository.Sources.list", on = on(), result = result } --: is(call, Sources_list)
				return call
			end),
			add = own_add and function(given, told)
			local given_noted = kinds.NewSource(watcher).note(given)
			return watching.called(function(own_told) return own_add(kinds.NewSource(watcher).unwrap(given), own_told) end, kinds.Source(watcher), watcher.began, function(result)
				local call = { does = "repository.Sources.add", on = on(), given = given_noted, result = result } --: is(call, Sources_add)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, repository.Sources)
		kept[1] = wrapped
		Sources_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Sources }, { repository.Sources })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Sources, { Watcher }, { watching.Kind(repository.Sources, repository.Sources) })
function texts.Sources(_)
	--: is(_, repository.Sources)
	return "Sources"
end
function walks.Sources(value, visitor)
	--: is(value, repository.Sources)
	--: is(visitor, Visitor)
	local take = visitor.Sources
	if take then take(value) end
end

function kinds.Repository(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, repository.Repository)
		return Repository_originals[value] or value
	end
	--: is_function(unwrap, { repository.Repository }, { repository.Repository })
	local function wrap(value)
		--: is(value, repository.Repository)
		local own_list_versions = value.list_versions
		local own_list_unsaved = value.list_unsaved
		local own_list_open_merges = value.list_open_merges
		local own_save_version = value.save_version
		local own_save_some = value.save_some
		local own_save_parts = value.save_parts
		local own_take_in_what_others_saved = value.take_in_what_others_saved
		local own_undo_last = value.undo_last
		local own_list_names = value.list_names
		local kept = {} --: is(kept, List(repository.Repository))
		local function on() return kept[1] or value end
		local wrapped = {
			is_seen_by_others = value.is_seen_by_others,
			list_versions = watching.listed(own_list_versions, kinds.Version(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Repository.list_versions", on = on(), part = part, result = result } --: is(call, Repository_list_versions)
				return call
			end, 1),
			list_unsaved = watching.called(own_list_unsaved, watching.list(kinds.Change(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_unsaved", on = on(), result = result } --: is(call, Repository_list_unsaved)
				return call
			end),
			list_open_merges = watching.called(own_list_open_merges, watching.list(kinds.Conflicted(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_open_merges", on = on(), result = result } --: is(call, Repository_list_open_merges)
				return call
			end),
			save_version = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Repository.save_version")).note(given)
			return watching.called(function(own_told) return own_save_version(watching.content(keeps(watcher, "Repository.save_version")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_version", on = on(), given = given_noted, result = result } --: is(call, Repository_save_version)
				return call
			end)(told)
		end,
			save_some = function(given, told)
			local given_noted = kinds.SomeToSave(watcher).note(given)
			return watching.called(function(own_told) return own_save_some(kinds.SomeToSave(watcher).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_some", on = on(), given = given_noted, result = result } --: is(call, Repository_save_some)
				return call
			end)(told)
		end,
			save_parts = own_save_parts and function(given, told)
			local given_noted = kinds.PartsToSave(watcher).note(given)
			return watching.called(function(own_told) return own_save_parts(kinds.PartsToSave(watcher).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_parts", on = on(), given = given_noted, result = result } --: is(call, Repository_save_parts)
				return call
			end)(told)
		end or nil,
			take_in_what_others_saved = own_take_in_what_others_saved and watching.called(own_take_in_what_others_saved, kinds.Merged(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.take_in_what_others_saved", on = on(), result = result } --: is(call, Repository_take_in_what_others_saved)
				return call
			end) or nil,
			undo_last = own_undo_last and watching.called(own_undo_last, watching.nothing, watcher.began, function(result)
				local call = { does = "repository.Repository.undo_last", on = on(), result = result } --: is(call, Repository_undo_last)
				return call
			end) or nil,
			list_names = own_list_names and watching.called(own_list_names, watching.list(kinds.NamedVersion(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_names", on = on(), result = result } --: is(call, Repository_list_names)
				return call
			end) or nil,
			branches = watching.optional(kinds.Branches(watcher)).wrap(value.branches),
			sources = watching.optional(kinds.Sources(watcher)).wrap(value.sources),
		} --: is(wrapped, repository.Repository)
		kept[1] = wrapped
		Repository_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { repository.Repository }, { repository.Repository })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Repository, { Watcher }, { watching.Kind(repository.Repository, repository.Repository) })
function texts.Repository(value)
	--: is(value, repository.Repository)
	return watching.fields("Repository", watching.field("is_seen_by_others", watching.boolean_text(value.is_seen_by_others)) .. watching.field("branches", watching.optional_text(texts.Branches)(value.branches)) .. watching.field("sources", watching.optional_text(texts.Sources)(value.sources)))
end
function walks.Repository(value, visitor)
	--: is(value, repository.Repository)
	--: is(visitor, Visitor)
	local take = visitor.Repository
	if take then take(value) end
	watching.walk_optional(walks.Branches)(value.branches, visitor)
	watching.walk_optional(walks.Sources)(value.sources, visitor)
end

function M.FileThen(value, watcher)
	--: is(value, repository.FileThen)
	--: is(watcher, Watcher)
	return kinds.FileThen(watcher).wrap(value)
end
--: is_function(M.FileThen, { repository.FileThen, Watcher }, { repository.FileThen })

function M.Version(value, watcher)
	--: is(value, repository.Version)
	--: is(watcher, Watcher)
	return kinds.Version(watcher).wrap(value)
end
--: is_function(M.Version, { repository.Version, Watcher }, { repository.Version })

function M.NamedVersion(value, watcher)
	--: is(value, repository.NamedVersion)
	--: is(watcher, Watcher)
	return kinds.NamedVersion(watcher).wrap(value)
end
--: is_function(M.NamedVersion, { repository.NamedVersion, Watcher }, { repository.NamedVersion })

function M.Conflict(value, watcher)
	--: is(value, repository.Conflict)
	--: is(watcher, Watcher)
	return kinds.Conflict(watcher).wrap(value)
end
--: is_function(M.Conflict, { repository.Conflict, Watcher }, { repository.Conflict })

function M.Conflicted(value, watcher)
	--: is(value, repository.Conflicted)
	--: is(watcher, Watcher)
	return kinds.Conflicted(watcher).wrap(value)
end
--: is_function(M.Conflicted, { repository.Conflicted, Watcher }, { repository.Conflicted })

function M.Branch(value, watcher)
	--: is(value, repository.Branch)
	--: is(watcher, Watcher)
	return kinds.Branch(watcher).wrap(value)
end
--: is_function(M.Branch, { repository.Branch, Watcher }, { repository.Branch })

function M.Branches(value, watcher)
	--: is(value, repository.Branches)
	--: is(watcher, Watcher)
	return kinds.Branches(watcher).wrap(value)
end
--: is_function(M.Branches, { repository.Branches, Watcher }, { repository.Branches })

function M.NeedsLogin(value, watcher)
	--: is(value, repository.NeedsLogin)
	--: is(watcher, Watcher)
	return kinds.NeedsLogin(watcher).wrap(value)
end
--: is_function(M.NeedsLogin, { repository.NeedsLogin, Watcher }, { repository.NeedsLogin })

function M.Source(value, watcher)
	--: is(value, repository.Source)
	--: is(watcher, Watcher)
	return kinds.Source(watcher).wrap(value)
end
--: is_function(M.Source, { repository.Source, Watcher }, { repository.Source })

function M.Sources(value, watcher)
	--: is(value, repository.Sources)
	--: is(watcher, Watcher)
	return kinds.Sources(watcher).wrap(value)
end
--: is_function(M.Sources, { repository.Sources, Watcher }, { repository.Sources })

function M.Repository(value, watcher)
	--: is(value, repository.Repository)
	--: is(watcher, Watcher)
	return kinds.Repository(watcher).wrap(value)
end
--: is_function(M.Repository, { repository.Repository, Watcher }, { repository.Repository })

function M.whole_Version(value)
	--: is(value, Version)
	return Version_whole[value]
end
--: is_function(M.whole_Version, { Version }, { Optional(repository.Version) })

function M.whole_NamedVersion(value)
	--: is(value, NamedVersion)
	return NamedVersion_whole[value]
end
--: is_function(M.whole_NamedVersion, { NamedVersion }, { Optional(repository.NamedVersion) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "repository.FileThen.read" then
		walks.FileThen(call.on, visitor)
	elseif call.does == "repository.FileThen.list_lines" then
		walks.FileThen(call.on, visitor)
	elseif call.does == "repository.Version.bring_back" then
		walks.Version(call.on, visitor)
		watching.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Version.list_files" then
		walks.Version(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.FileThen))(call.result, visitor)
	elseif call.does == "repository.Version.list_changes_since" then
		walks.Version(call.on, visitor)
		walks.Version(call.given, visitor)
		watching.walk_result(watching.walk_list(walks.Change))(call.result, visitor)
	elseif call.does == "repository.Version.add_name" then
		walks.Version(call.on, visitor)
	elseif call.does == "repository.NamedVersion.remove" then
		walks.NamedVersion(call.on, visitor)
	elseif call.does == "repository.Conflict.settle" then
		walks.Conflict(call.on, visitor)
	elseif call.does == "repository.Conflict.settle_by_removing" then
		walks.Conflict(call.on, visitor)
	elseif call.does == "repository.Conflicted.finish" then
		walks.Conflicted(call.on, visitor)
		watching.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Conflicted.give_up" then
		walks.Conflicted(call.on, visitor)
	elseif call.does == "repository.Branch.list_versions" then
		walks.Branch(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Version))(call.result, visitor)
	elseif call.does == "repository.Branch.merge" then
		walks.Branch(call.on, visitor)
		watching.walk_result(walks.Merged)(call.result, visitor)
	elseif call.does == "repository.Branch.switch_to" then
		walks.Branch(call.on, visitor)
	elseif call.does == "repository.Branch.remove" then
		walks.Branch(call.on, visitor)
	elseif call.does == "repository.Branches.list" then
		walks.Branches(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Branch))(call.result, visitor)
	elseif call.does == "repository.Branches.add" then
		walks.Branches(call.on, visitor)
		watching.walk_result(walks.Branch)(call.result, visitor)
	elseif call.does == "repository.NeedsLogin.go_on" then
		walks.NeedsLogin(call.on, visitor)
		watching.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.get_versions" then
		walks.Source(call.on, visitor)
		watching.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.send_versions" then
		walks.Source(call.on, visitor)
		watching.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.remove" then
		walks.Source(call.on, visitor)
	elseif call.does == "repository.Sources.list" then
		walks.Sources(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Source))(call.result, visitor)
	elseif call.does == "repository.Sources.add" then
		walks.Sources(call.on, visitor)
		watching.walk_result(walks.Source)(call.result, visitor)
	elseif call.does == "repository.Repository.list_versions" then
		walks.Repository(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Version))(call.result, visitor)
	elseif call.does == "repository.Repository.list_unsaved" then
		walks.Repository(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Change))(call.result, visitor)
	elseif call.does == "repository.Repository.list_open_merges" then
		walks.Repository(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Conflicted))(call.result, visitor)
	elseif call.does == "repository.Repository.save_version" then
		walks.Repository(call.on, visitor)
		watching.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.save_some" then
		walks.Repository(call.on, visitor)
		walks.SomeToSave(call.given, visitor)
		watching.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.save_parts" then
		walks.Repository(call.on, visitor)
		walks.PartsToSave(call.given, visitor)
		watching.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.take_in_what_others_saved" then
		walks.Repository(call.on, visitor)
		watching.walk_result(walks.Merged)(call.result, visitor)
	elseif call.does == "repository.Repository.undo_last" then
		walks.Repository(call.on, visitor)
	else
		walks.Repository(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.NamedVersion))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "repository.FileThen.read" then
		return texts.FileThen(call.on) .. ": read()" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "repository.FileThen.list_lines" then
		return texts.FileThen(call.on) .. ": list_lines()" .. watching.result_text(watching.list_text(texts.Line))(call.result)
	elseif call.does == "repository.Version.bring_back" then
		return texts.Version(call.on) .. ": bring_back(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Version.list_files" then
		return texts.Version(call.on) .. ": list_files(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.FileThen))(call.result)
	elseif call.does == "repository.Version.list_changes_since" then
		return texts.Version(call.on) .. ": list_changes_since(" .. texts.Version(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Change))(call.result)
	elseif call.does == "repository.Version.add_name" then
		return texts.Version(call.on) .. ": add_name(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.NamedVersion.remove" then
		return texts.NamedVersion(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Conflict.settle" then
		return texts.Conflict(call.on) .. ": settle(" .. watching.content_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Conflict.settle_by_removing" then
		return texts.Conflict(call.on) .. ": settle_by_removing()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Conflicted.finish" then
		return texts.Conflicted(call.on) .. ": finish(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Conflicted.give_up" then
		return texts.Conflicted(call.on) .. ": give_up()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Branch.list_versions" then
		return texts.Branch(call.on) .. ": list_versions(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Version))(call.result)
	elseif call.does == "repository.Branch.merge" then
		return texts.Branch(call.on) .. ": merge(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Merged)(call.result)
	elseif call.does == "repository.Branch.switch_to" then
		return texts.Branch(call.on) .. ": switch_to()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Branch.remove" then
		return texts.Branch(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Branches.list" then
		return texts.Branches(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Branch))(call.result)
	elseif call.does == "repository.Branches.add" then
		return texts.Branches(call.on) .. ": add(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Branch)(call.result)
	elseif call.does == "repository.NeedsLogin.go_on" then
		return texts.NeedsLogin(call.on) .. ": go_on(" .. watching.login_text(call.given) .. ")" .. watching.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.get_versions" then
		return texts.Source(call.on) .. ": get_versions()" .. watching.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.send_versions" then
		return texts.Source(call.on) .. ": send_versions()" .. watching.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.remove" then
		return texts.Source(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "repository.Sources.list" then
		return texts.Sources(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Source))(call.result)
	elseif call.does == "repository.Sources.add" then
		return texts.Sources(call.on) .. ": add(" .. texts.NewSource(call.given) .. ")" .. watching.result_text(texts.Source)(call.result)
	elseif call.does == "repository.Repository.list_versions" then
		return texts.Repository(call.on) .. ": list_versions(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Version))(call.result)
	elseif call.does == "repository.Repository.list_unsaved" then
		return texts.Repository(call.on) .. ": list_unsaved()" .. watching.result_text(watching.list_text(texts.Change))(call.result)
	elseif call.does == "repository.Repository.list_open_merges" then
		return texts.Repository(call.on) .. ": list_open_merges()" .. watching.result_text(watching.list_text(texts.Conflicted))(call.result)
	elseif call.does == "repository.Repository.save_version" then
		return texts.Repository(call.on) .. ": save_version(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.save_some" then
		return texts.Repository(call.on) .. ": save_some(" .. texts.SomeToSave(call.given) .. ")" .. watching.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.save_parts" then
		return texts.Repository(call.on) .. ": save_parts(" .. texts.PartsToSave(call.given) .. ")" .. watching.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.take_in_what_others_saved" then
		return texts.Repository(call.on) .. ": take_in_what_others_saved()" .. watching.result_text(texts.Merged)(call.result)
	elseif call.does == "repository.Repository.undo_last" then
		return texts.Repository(call.on) .. ": undo_last()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Repository(call.on) .. ": list_names()" .. watching.result_text(watching.list_text(texts.NamedVersion))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
