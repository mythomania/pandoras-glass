-- From lua/repositories/repository.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local repository = require("repositories.repository")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Branch.merge", "Conflict.settle", "Conflicted.finish", "FileThen.read", "Line.description", "Line.text", "PartToSave.content", "PartsToSave.description", "Repository.save_version", "SomeToSave.description", "Version.bring_back", "Version.description")
--: Line = { text = call_observer.Content, author_name = String, saved_at_unix_seconds = Number, description = call_observer.Content }
--: Version = { key = String, description = call_observer.Content, author_name = String, saved_at_unix_seconds = Number, bring_back = Function({ results.Content(String), results.ResultCallback(repository.Version) }, { results.Operation }), list_files = Function({ results.ResultCallback(results.ListPage(repository.FileThen)) }, { results.Operation }), list_changes_since = Function({ repository.Version, results.ResultCallback(List(repository.Change)) }, { results.Operation }), add_name = Optional(Function({ String, results.ResultCallback(results.NoValue) }, { results.Operation })) }
--: NamedVersion = { name = String, version = Version, remove = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: SomeToSave = { description = call_observer.Content, changes = List(repository.Change) }
--: PartToSave = { change = repository.Change, content = Optional(call_observer.Content) }
--: PartsToSave = { description = call_observer.Content, parts = List(PartToSave) }
--: MergedVersion = { discriminator = "merged", version = Version }
--: Merged = OneOf(MergedVersion, repository.NothingNew, repository.Conflicted)
--: FileThen_read = { does = "repository.FileThen.read", on = repository.FileThen, result = Optional(results.Result(call_observer.Content)) }
--: FileThen_list_lines = { does = "repository.FileThen.list_lines", on = repository.FileThen, result = Optional(results.Result(List(Line))) }
--: Version_bring_back = { does = "repository.Version.bring_back", on = Version, given = call_observer.Content, result = Optional(results.Result(Version)) }
--: Version_list_files = { does = "repository.Version.list_files", on = Version, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(repository.FileThen))) }
--: Version_list_changes_since = { does = "repository.Version.list_changes_since", on = Version, given = Version, result = Optional(results.Result(List(repository.Change))) }
--: Version_add_name = { does = "repository.Version.add_name", on = Version, given = String, result = Optional(results.Result(results.NoValue)) }
--: NamedVersion_remove = { does = "repository.NamedVersion.remove", on = NamedVersion, result = Optional(results.Result(results.NoValue)) }
--: Conflict_settle = { does = "repository.Conflict.settle", on = repository.Conflict, given = call_observer.Content, result = Optional(results.Result(results.NoValue)) }
--: Conflict_settle_by_removing = { does = "repository.Conflict.settle_by_removing", on = repository.Conflict, result = Optional(results.Result(results.NoValue)) }
--: Conflicted_finish = { does = "repository.Conflicted.finish", on = repository.Conflicted, given = call_observer.Content, result = Optional(results.Result(Version)) }
--: Conflicted_give_up = { does = "repository.Conflicted.give_up", on = repository.Conflicted, result = Optional(results.Result(results.NoValue)) }
--: Branch_list_versions = { does = "repository.Branch.list_versions", on = repository.Branch, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Version))) }
--: Branch_merge = { does = "repository.Branch.merge", on = repository.Branch, given = call_observer.Content, result = Optional(results.Result(Merged)) }
--: Branch_switch_to = { does = "repository.Branch.switch_to", on = repository.Branch, result = Optional(results.Result(results.NoValue)) }
--: Branch_remove = { does = "repository.Branch.remove", on = repository.Branch, result = Optional(results.Result(results.NoValue)) }
--: Branches_list = { does = "repository.Branches.list", on = repository.Branches, result = Optional(results.Result(List(repository.Branch))) }
--: Branches_add = { does = "repository.Branches.add", on = repository.Branches, given = String, result = Optional(results.Result(repository.Branch)) }
--: NeedsLogin_go_on = { does = "repository.NeedsLogin.go_on", on = repository.NeedsLogin, given = call_observer.RedactedCredentials, result = Optional(results.Result(repository.Got)) }
--: Source_get_versions = { does = "repository.Source.get_versions", on = repository.Source, result = Optional(results.Result(repository.Got)) }
--: Source_send_versions = { does = "repository.Source.send_versions", on = repository.Source, result = Optional(results.Result(repository.Got)) }
--: Source_remove = { does = "repository.Source.remove", on = repository.Source, result = Optional(results.Result(results.NoValue)) }
--: Sources_list = { does = "repository.Sources.list", on = repository.Sources, result = Optional(results.Result(List(repository.Source))) }
--: Sources_add = { does = "repository.Sources.add", on = repository.Sources, given = repository.NewSource, result = Optional(results.Result(repository.Source)) }
--: Repository_list_versions = { does = "repository.Repository.list_versions", on = repository.Repository, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Version))) }
--: Repository_list_unsaved = { does = "repository.Repository.list_unsaved", on = repository.Repository, result = Optional(results.Result(List(repository.Change))) }
--: Repository_list_open_merges = { does = "repository.Repository.list_open_merges", on = repository.Repository, result = Optional(results.Result(List(repository.Conflicted))) }
--: Repository_save_version = { does = "repository.Repository.save_version", on = repository.Repository, given = call_observer.Content, result = Optional(results.Result(Version)) }
--: Repository_save_some = { does = "repository.Repository.save_some", on = repository.Repository, given = SomeToSave, result = Optional(results.Result(Version)) }
--: Repository_save_parts = { does = "repository.Repository.save_parts", on = repository.Repository, given = PartsToSave, result = Optional(results.Result(Version)) }
--: Repository_take_in_what_others_saved = { does = "repository.Repository.take_in_what_others_saved", on = repository.Repository, result = Optional(results.Result(Merged)) }
--: Repository_undo_last = { does = "repository.Repository.undo_last", on = repository.Repository, result = Optional(results.Result(results.NoValue)) }
--: Repository_list_names = { does = "repository.Repository.list_names", on = repository.Repository, result = Optional(results.Result(List(NamedVersion))) }
--: Call = OneOf(FileThen_read, FileThen_list_lines, Version_bring_back, Version_list_files, Version_list_changes_since, Version_add_name, NamedVersion_remove, Conflict_settle, Conflict_settle_by_removing, Conflicted_finish, Conflicted_give_up, Branch_list_versions, Branch_merge, Branch_switch_to, Branch_remove, Branches_list, Branches_add, NeedsLogin_go_on, Source_get_versions, Source_send_versions, Source_remove, Sources_list, Sources_add, Repository_list_versions, Repository_list_unsaved, Repository_list_open_merges, Repository_save_version, Repository_save_some, Repository_save_parts, Repository_take_in_what_others_saved, Repository_undo_last, Repository_list_names)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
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
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Line, Line))
	local function create_observed_value(value)
		--: is(value, repository.Line)
		--: returns(Line)
		local own = { text = call_observer.content(keeps(watcher, "Line.text")).create_observed_value(value.text), author_name = value.author_name, saved_at_unix_seconds = value.saved_at_unix_seconds, description = call_observer.content(keeps(watcher, "Line.description")).create_observed_value(value.description) } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return call_observer.fields("Line", call_observer.field("text", call_observer.content_text(value.text)) .. call_observer.field("author_name", call_observer.quoted(value.author_name)) .. call_observer.field("saved_at_unix_seconds", call_observer.number_text(value.saved_at_unix_seconds)) .. call_observer.field("description", call_observer.content_text(value.description)))
end

function kinds.FileThen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.FileThen, repository.FileThen))
	local function unwrap(value)
		--: is(value, repository.FileThen)
		--: returns(repository.FileThen)
		return FileThen_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.FileThen)
		--: returns(repository.FileThen)
		local own_read = value.read
		local own_list_lines = value.list_lines
		local kept = {} --: is(kept, List(repository.FileThen))
		local function on() return kept[1] or value end
		local wrapped = {
			path = value.path,
			read = call_observer.wrap_async_function(own_read, call_observer.content(keeps(watcher, "FileThen.read")), watcher.began, function(result)
				local call = { does = "repository.FileThen.read", on = on(), result = result } --: is(call, FileThen_read)
				return call
			end),
			list_lines = own_list_lines and call_observer.wrap_async_function(own_list_lines, call_observer.list(kinds.Line(watcher)), watcher.began, function(result)
				local call = { does = "repository.FileThen.list_lines", on = on(), result = result } --: is(call, FileThen_list_lines)
				return call
			end) or nil,
		} --: is(wrapped, repository.FileThen)
		kept[1] = wrapped
		FileThen_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FileThen(value)
	--: is(value, repository.FileThen)
	--: returns(String)
	return call_observer.fields("FileThen", call_observer.field("path", call_observer.quoted(value.path)))
end
function walks.FileThen(value, visitor)
	--: is(value, repository.FileThen)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FileThen
	if take then take(value) end
end

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Change, repository.Change))
	local function unwrap(value)
		--: is(value, repository.Change)
		--: returns(repository.Change)
		return { path = value.path, before = call_observer.optional(kinds.FileThen(watcher)).unwrap(value.before), after = call_observer.optional(kinds.FileThen(watcher)).unwrap(value.after) }
	end
	local function wrap(value)
		--: is(value, repository.Change)
		--: returns(repository.Change)
		return {
			path = value.path,
			before = call_observer.optional(kinds.FileThen(watcher)).wrap(value.before),
			after = call_observer.optional(kinds.FileThen(watcher)).wrap(value.after),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Change(value)
	--: is(value, repository.Change)
	--: returns(String)
	return call_observer.fields("Change", call_observer.field("path", call_observer.quoted(value.path)) .. call_observer.field("before", call_observer.optional_text(texts.FileThen)(value.before)) .. call_observer.field("after", call_observer.optional_text(texts.FileThen)(value.after)))
end
function walks.Change(value, visitor)
	--: is(value, repository.Change)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(walks.FileThen)(value.before, visitor)
	call_observer.walk_optional(walks.FileThen)(value.after, visitor)
end

function kinds.Version(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Version, Version))
	local function create_observed_value(value)
		--: is(value, repository.Version)
		--: returns(Version)
		local own = { key = value.key, description = call_observer.content(keeps(watcher, "Version.description")).create_observed_value(value.description), author_name = value.author_name, saved_at_unix_seconds = value.saved_at_unix_seconds, bring_back = value.bring_back, list_files = value.list_files, list_changes_since = value.list_changes_since, add_name = value.add_name } --: is(own, Version)
		if keeps(watcher, "Version.description") then Version_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, repository.Version)
		--: returns(repository.Version)
		return Version_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Version)
		--: returns(repository.Version)
		local own_bring_back = value.bring_back
		local own_list_files = value.list_files
		local own_list_changes_since = value.list_changes_since
		local own_add_name = value.add_name
		local kept = {} --: is(kept, List(repository.Version))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			description = value.description,
			author_name = value.author_name,
			saved_at_unix_seconds = value.saved_at_unix_seconds,
			bring_back = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "Version.bring_back")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_bring_back(call_observer.content(keeps(watcher, "Version.bring_back")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Version.bring_back", on = on(), given = given_noted, result = result } --: is(call, Version_bring_back)
				return call
			end)(told)
		end,
			list_files = call_observer.wrap_list_function(own_list_files, kinds.FileThen(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Version.list_files", on = on(), part = part, result = result } --: is(call, Version_list_files)
				return call
			end, 1),
			list_changes_since = function(given, told)
			local given_noted = kinds.Version(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_list_changes_since(kinds.Version(watcher).unwrap(given), own_told) end, call_observer.list(kinds.Change(watcher)), watcher.began, function(result)
				local call = { does = "repository.Version.list_changes_since", on = on(), given = given_noted, result = result } --: is(call, Version_list_changes_since)
				return call
			end)(told)
		end,
			add_name = own_add_name and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_name(call_observer.text.unwrap(given), own_told) end, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Version.add_name", on = on(), given = given_noted, result = result } --: is(call, Version_add_name)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, repository.Version)
		kept[1] = wrapped
		Version_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Version(value)
	--: is(value, Version)
	--: returns(String)
	return call_observer.fields("Version", call_observer.field("key", call_observer.quoted(value.key)) .. call_observer.field("description", call_observer.content_text(value.description)) .. call_observer.field("author_name", call_observer.quoted(value.author_name)) .. call_observer.field("saved_at_unix_seconds", call_observer.number_text(value.saved_at_unix_seconds)))
end
function walks.Version(value, visitor)
	--: is(value, Version)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Version
	if take then take(value) end
end

function kinds.NamedVersion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.NamedVersion, NamedVersion))
	local function create_observed_value(value)
		--: is(value, repository.NamedVersion)
		--: returns(NamedVersion)
		local own = { name = value.name, version = kinds.Version(watcher).create_observed_value(value.version), remove = value.remove } --: is(own, NamedVersion)
		if keeps(watcher, "Version.description") then NamedVersion_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, repository.NamedVersion)
		--: returns(repository.NamedVersion)
		return NamedVersion_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.NamedVersion)
		--: returns(repository.NamedVersion)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.NamedVersion))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			name = value.name,
			version = kinds.Version(watcher).wrap(value.version),
			remove = call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.NamedVersion.remove", on = on(), result = result } --: is(call, NamedVersion_remove)
				return call
			end),
		} --: is(wrapped, repository.NamedVersion)
		kept[1] = wrapped
		NamedVersion_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NamedVersion(value)
	--: is(value, NamedVersion)
	--: returns(String)
	return call_observer.fields("NamedVersion", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("version", texts.Version(value.version)))
end
function walks.NamedVersion(value, visitor)
	--: is(value, NamedVersion)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NamedVersion
	if take then take(value) end
	walks.Version(value.version, visitor)
end

function kinds.SomeToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.SomeToSave, SomeToSave))
	local function create_observed_value(value)
		--: is(value, repository.SomeToSave)
		--: returns(SomeToSave)
		local own = { description = call_observer.content(keeps(watcher, "SomeToSave.description")).create_observed_value(value.description), changes = value.changes } --: is(own, SomeToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, repository.SomeToSave)
		--: returns(repository.SomeToSave)
		return { description = value.description, changes = call_observer.list(kinds.Change(watcher)).unwrap(value.changes) }
	end
	local function wrap(value)
		--: is(value, repository.SomeToSave)
		--: returns(repository.SomeToSave)
		return {
			description = value.description,
			changes = call_observer.list(kinds.Change(watcher)).wrap(value.changes),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SomeToSave(value)
	--: is(value, SomeToSave)
	--: returns(String)
	return call_observer.fields("SomeToSave", call_observer.field("description", call_observer.content_text(value.description)) .. call_observer.field("changes", call_observer.list_text(texts.Change)(value.changes)))
end
function walks.SomeToSave(value, visitor)
	--: is(value, SomeToSave)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Change)(value.changes, visitor)
end

function kinds.PartToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.PartToSave, PartToSave))
	local function create_observed_value(value)
		--: is(value, repository.PartToSave)
		--: returns(PartToSave)
		local own = { change = value.change, content = call_observer.optional(call_observer.content(keeps(watcher, "PartToSave.content"))).create_observed_value(value.content) } --: is(own, PartToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, repository.PartToSave)
		--: returns(repository.PartToSave)
		return { change = kinds.Change(watcher).unwrap(value.change), content = value.content }
	end
	local function wrap(value)
		--: is(value, repository.PartToSave)
		--: returns(repository.PartToSave)
		return {
			change = kinds.Change(watcher).wrap(value.change),
			content = value.content,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PartToSave(value)
	--: is(value, PartToSave)
	--: returns(String)
	return call_observer.fields("PartToSave", call_observer.field("change", texts.Change(value.change)) .. call_observer.field("content", call_observer.optional_text(call_observer.content_text)(value.content)))
end
function walks.PartToSave(value, visitor)
	--: is(value, PartToSave)
	--: is(visitor, Visitor)
	--: returns()
	walks.Change(value.change, visitor)
end

function kinds.PartsToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.PartsToSave, PartsToSave))
	local function create_observed_value(value)
		--: is(value, repository.PartsToSave)
		--: returns(PartsToSave)
		local own = { description = call_observer.content(keeps(watcher, "PartsToSave.description")).create_observed_value(value.description), parts = call_observer.list(kinds.PartToSave(watcher)).create_observed_value(value.parts) } --: is(own, PartsToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, repository.PartsToSave)
		--: returns(repository.PartsToSave)
		return { description = value.description, parts = call_observer.list(kinds.PartToSave(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, repository.PartsToSave)
		--: returns(repository.PartsToSave)
		return {
			description = value.description,
			parts = call_observer.list(kinds.PartToSave(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.PartsToSave(value)
	--: is(value, PartsToSave)
	--: returns(String)
	return call_observer.fields("PartsToSave", call_observer.field("description", call_observer.content_text(value.description)) .. call_observer.field("parts", call_observer.list_text(texts.PartToSave)(value.parts)))
end
function walks.PartsToSave(value, visitor)
	--: is(value, PartsToSave)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.PartToSave)(value.parts, visitor)
end

function kinds.Conflict(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Conflict, repository.Conflict))
	local function unwrap(value)
		--: is(value, repository.Conflict)
		--: returns(repository.Conflict)
		return Conflict_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Conflict)
		--: returns(repository.Conflict)
		local own_settle = value.settle
		local own_settle_by_removing = value.settle_by_removing
		local kept = {} --: is(kept, List(repository.Conflict))
		local function on() return kept[1] or value end
		local wrapped = {
			path = value.path,
			before = call_observer.optional(kinds.FileThen(watcher)).wrap(value.before),
			ours = call_observer.optional(kinds.FileThen(watcher)).wrap(value.ours),
			theirs = call_observer.optional(kinds.FileThen(watcher)).wrap(value.theirs),
			settle = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "Conflict.settle")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_settle(call_observer.content(keeps(watcher, "Conflict.settle")).unwrap(given), own_told) end, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Conflict.settle", on = on(), given = given_noted, result = result } --: is(call, Conflict_settle)
				return call
			end)(told)
		end,
			settle_by_removing = call_observer.wrap_async_function(own_settle_by_removing, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Conflict.settle_by_removing", on = on(), result = result } --: is(call, Conflict_settle_by_removing)
				return call
			end),
		} --: is(wrapped, repository.Conflict)
		kept[1] = wrapped
		Conflict_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Conflict(value)
	--: is(value, repository.Conflict)
	--: returns(String)
	return call_observer.fields("Conflict", call_observer.field("path", call_observer.quoted(value.path)) .. call_observer.field("before", call_observer.optional_text(texts.FileThen)(value.before)) .. call_observer.field("ours", call_observer.optional_text(texts.FileThen)(value.ours)) .. call_observer.field("theirs", call_observer.optional_text(texts.FileThen)(value.theirs)))
end
function walks.Conflict(value, visitor)
	--: is(value, repository.Conflict)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Conflict
	if take then take(value) end
	call_observer.walk_optional(walks.FileThen)(value.before, visitor)
	call_observer.walk_optional(walks.FileThen)(value.ours, visitor)
	call_observer.walk_optional(walks.FileThen)(value.theirs, visitor)
end

function kinds.Conflicted(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Conflicted, repository.Conflicted))
	local function unwrap(value)
		--: is(value, repository.Conflicted)
		--: returns(repository.Conflicted)
		return Conflicted_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Conflicted)
		--: returns(repository.Conflicted)
		local own_finish = value.finish
		local own_give_up = value.give_up
		local kept = {} --: is(kept, List(repository.Conflicted))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "conflicted",
			conflicts = call_observer.list(kinds.Conflict(watcher)).wrap(value.conflicts),
			finish = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "Conflicted.finish")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_finish(call_observer.content(keeps(watcher, "Conflicted.finish")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Conflicted.finish", on = on(), given = given_noted, result = result } --: is(call, Conflicted_finish)
				return call
			end)(told)
		end,
			give_up = own_give_up and call_observer.wrap_async_function(own_give_up, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Conflicted.give_up", on = on(), result = result } --: is(call, Conflicted_give_up)
				return call
			end) or nil,
		} --: is(wrapped, repository.Conflicted)
		kept[1] = wrapped
		Conflicted_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Conflicted(value)
	--: is(value, repository.Conflicted)
	--: returns(String)
	return call_observer.fields("Conflicted", call_observer.field("conflicts", call_observer.list_text(texts.Conflict)(value.conflicts)))
end
function walks.Conflicted(value, visitor)
	--: is(value, repository.Conflicted)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Conflicted
	if take then take(value) end
	call_observer.walk_list(walks.Conflict)(value.conflicts, visitor)
end

function kinds.MergedVersion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.MergedVersion, MergedVersion))
	local function create_observed_value(value)
		--: is(value, repository.MergedVersion)
		--: returns(MergedVersion)
		local own = { discriminator = "merged", version = kinds.Version(watcher).create_observed_value(value.version) } --: is(own, MergedVersion)
		return own
	end
	local function unwrap(value)
		--: is(value, repository.MergedVersion)
		--: returns(repository.MergedVersion)
		return { discriminator = "merged", version = kinds.Version(watcher).unwrap(value.version) }
	end
	local function wrap(value)
		--: is(value, repository.MergedVersion)
		--: returns(repository.MergedVersion)
		return {
			discriminator = "merged",
			version = kinds.Version(watcher).wrap(value.version),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.MergedVersion(value)
	--: is(value, MergedVersion)
	--: returns(String)
	return call_observer.fields("MergedVersion", call_observer.field("version", texts.Version(value.version)))
end
function walks.MergedVersion(value, visitor)
	--: is(value, MergedVersion)
	--: is(visitor, Visitor)
	--: returns()
	walks.Version(value.version, visitor)
end

function kinds.NothingNew(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repository.NothingNew, repository.NothingNew))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NothingNew(_)
	--: is(_, repository.NothingNew)
	--: returns(String)
	return "NothingNew"
end

function kinds.Merged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Merged, Merged))
	local function create_observed_value(value)
		--: is(value, repository.Merged)
		--: returns(Merged)
		if value.discriminator == "merged" then return kinds.MergedVersion(watcher).create_observed_value(value)
		elseif value.discriminator == "nothing new" then return kinds.NothingNew(watcher).create_observed_value(value)
		else return kinds.Conflicted(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, repository.Merged)
		--: returns(repository.Merged)
		if value.discriminator == "merged" then return kinds.MergedVersion(watcher).unwrap(value)
		elseif value.discriminator == "nothing new" then return kinds.NothingNew(watcher).unwrap(value)
		else return kinds.Conflicted(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, repository.Merged)
		--: returns(repository.Merged)
		if value.discriminator == "merged" then return kinds.MergedVersion(watcher).wrap(value)
		elseif value.discriminator == "nothing new" then return kinds.NothingNew(watcher).wrap(value)
		else return kinds.Conflicted(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Merged(value)
	--: is(value, Merged)
	--: returns(String)
		if value.discriminator == "merged" then return texts.MergedVersion(value)
		elseif value.discriminator == "nothing new" then return texts.NothingNew(value)
		else return texts.Conflicted(value) end
end
function walks.Merged(value, visitor)
	--: is(value, Merged)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "merged" then walks.MergedVersion(value, visitor)
		elseif value.discriminator == "nothing new" then return
		else walks.Conflicted(value, visitor) end
end

function kinds.Branch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Branch, repository.Branch))
	local function unwrap(value)
		--: is(value, repository.Branch)
		--: returns(repository.Branch)
		return Branch_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Branch)
		--: returns(repository.Branch)
		local own_list_versions = value.list_versions
		local own_merge = value.merge
		local own_switch_to = value.switch_to
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.Branch))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_current = value.is_current,
			list_versions = call_observer.wrap_list_function(own_list_versions, kinds.Version(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Branch.list_versions", on = on(), part = part, result = result } --: is(call, Branch_list_versions)
				return call
			end, 1),
			merge = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "Branch.merge")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_merge(call_observer.content(keeps(watcher, "Branch.merge")).unwrap(given), own_told) end, kinds.Merged(watcher), watcher.began, function(result)
				local call = { does = "repository.Branch.merge", on = on(), given = given_noted, result = result } --: is(call, Branch_merge)
				return call
			end)(told)
		end,
			switch_to = own_switch_to and call_observer.wrap_async_function(own_switch_to, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Branch.switch_to", on = on(), result = result } --: is(call, Branch_switch_to)
				return call
			end) or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Branch.remove", on = on(), result = result } --: is(call, Branch_remove)
				return call
			end) or nil,
		} --: is(wrapped, repository.Branch)
		kept[1] = wrapped
		Branch_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Branch(value)
	--: is(value, repository.Branch)
	--: returns(String)
	return call_observer.fields("Branch", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("is_current", call_observer.boolean_text(value.is_current)))
end
function walks.Branch(value, visitor)
	--: is(value, repository.Branch)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Branch
	if take then take(value) end
end

function kinds.Branches(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Branches, repository.Branches))
	local function unwrap(value)
		--: is(value, repository.Branches)
		--: returns(repository.Branches)
		return Branches_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Branches)
		--: returns(repository.Branches)
		local own_list = value.list
		local own_add = value.add
		local kept = {} --: is(kept, List(repository.Branches))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.list(kinds.Branch(watcher)), watcher.began, function(result)
				local call = { does = "repository.Branches.list", on = on(), result = result } --: is(call, Branches_list)
				return call
			end),
			add = function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add(call_observer.text.unwrap(given), own_told) end, kinds.Branch(watcher), watcher.began, function(result)
				local call = { does = "repository.Branches.add", on = on(), given = given_noted, result = result } --: is(call, Branches_add)
				return call
			end)(told)
		end,
		} --: is(wrapped, repository.Branches)
		kept[1] = wrapped
		Branches_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Branches(_)
	--: is(_, repository.Branches)
	--: returns(String)
	return "Branches"
end
function walks.Branches(value, visitor)
	--: is(value, repository.Branches)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Branches
	if take then take(value) end
end

function kinds.GotAll(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repository.GotAll, repository.GotAll))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.GotAll(_)
	--: is(_, repository.GotAll)
	--: returns(String)
	return "GotAll"
end

function kinds.NeedsLogin(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.NeedsLogin, repository.NeedsLogin))
	local function unwrap(value)
		--: is(value, repository.NeedsLogin)
		--: returns(repository.NeedsLogin)
		return NeedsLogin_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.NeedsLogin)
		--: returns(repository.NeedsLogin)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(repository.NeedsLogin))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "needs login",
			for_what = value.for_what,
			go_on = function(given, told)
			local given_noted = call_observer.login.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(call_observer.login.unwrap(given), own_told) end, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.NeedsLogin.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsLogin_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, repository.NeedsLogin)
		kept[1] = wrapped
		NeedsLogin_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NeedsLogin(value)
	--: is(value, repository.NeedsLogin)
	--: returns(String)
	return call_observer.fields("NeedsLogin", call_observer.field("for_what", call_observer.quoted(value.for_what)))
end
function walks.NeedsLogin(value, visitor)
	--: is(value, repository.NeedsLogin)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NeedsLogin
	if take then take(value) end
end

function kinds.Got(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Got, repository.Got))
	local function unwrap(value)
		--: is(value, repository.Got)
		--: returns(repository.Got)
		if value.discriminator == "done" then return kinds.GotAll(watcher).unwrap(value)
		else return kinds.NeedsLogin(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, repository.Got)
		--: returns(repository.Got)
		if value.discriminator == "done" then return kinds.GotAll(watcher).wrap(value)
		else return kinds.NeedsLogin(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Got(value)
	--: is(value, repository.Got)
	--: returns(String)
		if value.discriminator == "done" then return texts.GotAll(value)
		else return texts.NeedsLogin(value) end
end
function walks.Got(value, visitor)
	--: is(value, repository.Got)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "done" then return
		else walks.NeedsLogin(value, visitor) end
end

function kinds.Source(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Source, repository.Source))
	local function unwrap(value)
		--: is(value, repository.Source)
		--: returns(repository.Source)
		return Source_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Source)
		--: returns(repository.Source)
		local own_get_versions = value.get_versions
		local own_send_versions = value.send_versions
		local own_remove = value.remove
		local kept = {} --: is(kept, List(repository.Source))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			address = value.address,
			get_versions = call_observer.wrap_async_function(own_get_versions, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.Source.get_versions", on = on(), result = result } --: is(call, Source_get_versions)
				return call
			end),
			send_versions = call_observer.wrap_async_function(own_send_versions, kinds.Got(watcher), watcher.began, function(result)
				local call = { does = "repository.Source.send_versions", on = on(), result = result } --: is(call, Source_send_versions)
				return call
			end),
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Source.remove", on = on(), result = result } --: is(call, Source_remove)
				return call
			end) or nil,
		} --: is(wrapped, repository.Source)
		kept[1] = wrapped
		Source_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Source(value)
	--: is(value, repository.Source)
	--: returns(String)
	return call_observer.fields("Source", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("address", call_observer.quoted(value.address)))
end
function walks.Source(value, visitor)
	--: is(value, repository.Source)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Source
	if take then take(value) end
end

function kinds.NewSource(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repository.NewSource, repository.NewSource))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NewSource(value)
	--: is(value, repository.NewSource)
	--: returns(String)
	return call_observer.fields("NewSource", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("address", call_observer.quoted(value.address)))
end

function kinds.Sources(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Sources, repository.Sources))
	local function unwrap(value)
		--: is(value, repository.Sources)
		--: returns(repository.Sources)
		return Sources_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Sources)
		--: returns(repository.Sources)
		local own_list = value.list
		local own_add = value.add
		local kept = {} --: is(kept, List(repository.Sources))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.list(kinds.Source(watcher)), watcher.began, function(result)
				local call = { does = "repository.Sources.list", on = on(), result = result } --: is(call, Sources_list)
				return call
			end),
			add = own_add and function(given, told)
			local given_noted = kinds.NewSource(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add(kinds.NewSource(watcher).unwrap(given), own_told) end, kinds.Source(watcher), watcher.began, function(result)
				local call = { does = "repository.Sources.add", on = on(), given = given_noted, result = result } --: is(call, Sources_add)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, repository.Sources)
		kept[1] = wrapped
		Sources_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Sources(_)
	--: is(_, repository.Sources)
	--: returns(String)
	return "Sources"
end
function walks.Sources(value, visitor)
	--: is(value, repository.Sources)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Sources
	if take then take(value) end
end

function kinds.Repository(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(repository.Repository, repository.Repository))
	local function unwrap(value)
		--: is(value, repository.Repository)
		--: returns(repository.Repository)
		return Repository_originals[value] or value
	end
	local function wrap(value)
		--: is(value, repository.Repository)
		--: returns(repository.Repository)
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
			list_versions = call_observer.wrap_list_function(own_list_versions, kinds.Version(watcher), watcher.began, function(part, result)
				local call = { does = "repository.Repository.list_versions", on = on(), part = part, result = result } --: is(call, Repository_list_versions)
				return call
			end, 1),
			list_unsaved = call_observer.wrap_async_function(own_list_unsaved, call_observer.list(kinds.Change(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_unsaved", on = on(), result = result } --: is(call, Repository_list_unsaved)
				return call
			end),
			list_open_merges = call_observer.wrap_async_function(own_list_open_merges, call_observer.list(kinds.Conflicted(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_open_merges", on = on(), result = result } --: is(call, Repository_list_open_merges)
				return call
			end),
			save_version = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "Repository.save_version")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save_version(call_observer.content(keeps(watcher, "Repository.save_version")).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_version", on = on(), given = given_noted, result = result } --: is(call, Repository_save_version)
				return call
			end)(told)
		end,
			save_some = function(given, told)
			local given_noted = kinds.SomeToSave(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save_some(kinds.SomeToSave(watcher).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_some", on = on(), given = given_noted, result = result } --: is(call, Repository_save_some)
				return call
			end)(told)
		end,
			save_parts = own_save_parts and function(given, told)
			local given_noted = kinds.PartsToSave(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save_parts(kinds.PartsToSave(watcher).unwrap(given), own_told) end, kinds.Version(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.save_parts", on = on(), given = given_noted, result = result } --: is(call, Repository_save_parts)
				return call
			end)(told)
		end or nil,
			take_in_what_others_saved = own_take_in_what_others_saved and call_observer.wrap_async_function(own_take_in_what_others_saved, kinds.Merged(watcher), watcher.began, function(result)
				local call = { does = "repository.Repository.take_in_what_others_saved", on = on(), result = result } --: is(call, Repository_take_in_what_others_saved)
				return call
			end) or nil,
			undo_last = own_undo_last and call_observer.wrap_async_function(own_undo_last, call_observer.no_value, watcher.began, function(result)
				local call = { does = "repository.Repository.undo_last", on = on(), result = result } --: is(call, Repository_undo_last)
				return call
			end) or nil,
			list_names = own_list_names and call_observer.wrap_async_function(own_list_names, call_observer.list(kinds.NamedVersion(watcher)), watcher.began, function(result)
				local call = { does = "repository.Repository.list_names", on = on(), result = result } --: is(call, Repository_list_names)
				return call
			end) or nil,
			branches = call_observer.optional(kinds.Branches(watcher)).wrap(value.branches),
			sources = call_observer.optional(kinds.Sources(watcher)).wrap(value.sources),
		} --: is(wrapped, repository.Repository)
		kept[1] = wrapped
		Repository_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Repository(value)
	--: is(value, repository.Repository)
	--: returns(String)
	return call_observer.fields("Repository", call_observer.field("is_seen_by_others", call_observer.boolean_text(value.is_seen_by_others)) .. call_observer.field("branches", call_observer.optional_text(texts.Branches)(value.branches)) .. call_observer.field("sources", call_observer.optional_text(texts.Sources)(value.sources)))
end
function walks.Repository(value, visitor)
	--: is(value, repository.Repository)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Repository
	if take then take(value) end
	call_observer.walk_optional(walks.Branches)(value.branches, visitor)
	call_observer.walk_optional(walks.Sources)(value.sources, visitor)
end

function M.FileThen(value, watcher)
	--: is(value, repository.FileThen)
	--: is(watcher, Watcher)
	--: returns(repository.FileThen)
	return kinds.FileThen(watcher).wrap(value)
end

function M.Version(value, watcher)
	--: is(value, repository.Version)
	--: is(watcher, Watcher)
	--: returns(repository.Version)
	return kinds.Version(watcher).wrap(value)
end

function M.NamedVersion(value, watcher)
	--: is(value, repository.NamedVersion)
	--: is(watcher, Watcher)
	--: returns(repository.NamedVersion)
	return kinds.NamedVersion(watcher).wrap(value)
end

function M.Conflict(value, watcher)
	--: is(value, repository.Conflict)
	--: is(watcher, Watcher)
	--: returns(repository.Conflict)
	return kinds.Conflict(watcher).wrap(value)
end

function M.Conflicted(value, watcher)
	--: is(value, repository.Conflicted)
	--: is(watcher, Watcher)
	--: returns(repository.Conflicted)
	return kinds.Conflicted(watcher).wrap(value)
end

function M.Branch(value, watcher)
	--: is(value, repository.Branch)
	--: is(watcher, Watcher)
	--: returns(repository.Branch)
	return kinds.Branch(watcher).wrap(value)
end

function M.Branches(value, watcher)
	--: is(value, repository.Branches)
	--: is(watcher, Watcher)
	--: returns(repository.Branches)
	return kinds.Branches(watcher).wrap(value)
end

function M.NeedsLogin(value, watcher)
	--: is(value, repository.NeedsLogin)
	--: is(watcher, Watcher)
	--: returns(repository.NeedsLogin)
	return kinds.NeedsLogin(watcher).wrap(value)
end

function M.Source(value, watcher)
	--: is(value, repository.Source)
	--: is(watcher, Watcher)
	--: returns(repository.Source)
	return kinds.Source(watcher).wrap(value)
end

function M.Sources(value, watcher)
	--: is(value, repository.Sources)
	--: is(watcher, Watcher)
	--: returns(repository.Sources)
	return kinds.Sources(watcher).wrap(value)
end

function M.Repository(value, watcher)
	--: is(value, repository.Repository)
	--: is(watcher, Watcher)
	--: returns(repository.Repository)
	return kinds.Repository(watcher).wrap(value)
end

function M.whole_Version(value)
	--: is(value, Version)
	--: returns(Optional(repository.Version))
	return Version_whole[value]
end

function M.whole_NamedVersion(value)
	--: is(value, NamedVersion)
	--: returns(Optional(repository.NamedVersion))
	return NamedVersion_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "repository.FileThen.read" then
		walks.FileThen(call.on, visitor)
	elseif call.does == "repository.FileThen.list_lines" then
		walks.FileThen(call.on, visitor)
	elseif call.does == "repository.Version.bring_back" then
		walks.Version(call.on, visitor)
		call_observer.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Version.list_files" then
		walks.Version(call.on, visitor)
		call_observer.walk_result(call_observer.walk_some(walks.FileThen))(call.result, visitor)
	elseif call.does == "repository.Version.list_changes_since" then
		walks.Version(call.on, visitor)
		walks.Version(call.given, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Change))(call.result, visitor)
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
		call_observer.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Conflicted.give_up" then
		walks.Conflicted(call.on, visitor)
	elseif call.does == "repository.Branch.list_versions" then
		walks.Branch(call.on, visitor)
		call_observer.walk_result(call_observer.walk_some(walks.Version))(call.result, visitor)
	elseif call.does == "repository.Branch.merge" then
		walks.Branch(call.on, visitor)
		call_observer.walk_result(walks.Merged)(call.result, visitor)
	elseif call.does == "repository.Branch.switch_to" then
		walks.Branch(call.on, visitor)
	elseif call.does == "repository.Branch.remove" then
		walks.Branch(call.on, visitor)
	elseif call.does == "repository.Branches.list" then
		walks.Branches(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Branch))(call.result, visitor)
	elseif call.does == "repository.Branches.add" then
		walks.Branches(call.on, visitor)
		call_observer.walk_result(walks.Branch)(call.result, visitor)
	elseif call.does == "repository.NeedsLogin.go_on" then
		walks.NeedsLogin(call.on, visitor)
		call_observer.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.get_versions" then
		walks.Source(call.on, visitor)
		call_observer.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.send_versions" then
		walks.Source(call.on, visitor)
		call_observer.walk_result(walks.Got)(call.result, visitor)
	elseif call.does == "repository.Source.remove" then
		walks.Source(call.on, visitor)
	elseif call.does == "repository.Sources.list" then
		walks.Sources(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Source))(call.result, visitor)
	elseif call.does == "repository.Sources.add" then
		walks.Sources(call.on, visitor)
		call_observer.walk_result(walks.Source)(call.result, visitor)
	elseif call.does == "repository.Repository.list_versions" then
		walks.Repository(call.on, visitor)
		call_observer.walk_result(call_observer.walk_some(walks.Version))(call.result, visitor)
	elseif call.does == "repository.Repository.list_unsaved" then
		walks.Repository(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Change))(call.result, visitor)
	elseif call.does == "repository.Repository.list_open_merges" then
		walks.Repository(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Conflicted))(call.result, visitor)
	elseif call.does == "repository.Repository.save_version" then
		walks.Repository(call.on, visitor)
		call_observer.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.save_some" then
		walks.Repository(call.on, visitor)
		walks.SomeToSave(call.given, visitor)
		call_observer.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.save_parts" then
		walks.Repository(call.on, visitor)
		walks.PartsToSave(call.given, visitor)
		call_observer.walk_result(walks.Version)(call.result, visitor)
	elseif call.does == "repository.Repository.take_in_what_others_saved" then
		walks.Repository(call.on, visitor)
		call_observer.walk_result(walks.Merged)(call.result, visitor)
	elseif call.does == "repository.Repository.undo_last" then
		walks.Repository(call.on, visitor)
	else
		walks.Repository(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.NamedVersion))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "repository.FileThen.read" then
		return texts.FileThen(call.on) .. ": read()" .. call_observer.result_text(call_observer.content_text)(call.result)
	elseif call.does == "repository.FileThen.list_lines" then
		return texts.FileThen(call.on) .. ": list_lines()" .. call_observer.result_text(call_observer.list_text(texts.Line))(call.result)
	elseif call.does == "repository.Version.bring_back" then
		return texts.Version(call.on) .. ": bring_back(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Version.list_files" then
		return texts.Version(call.on) .. ": list_files(part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.FileThen))(call.result)
	elseif call.does == "repository.Version.list_changes_since" then
		return texts.Version(call.on) .. ": list_changes_since(" .. texts.Version(call.given) .. ")" .. call_observer.result_text(call_observer.list_text(texts.Change))(call.result)
	elseif call.does == "repository.Version.add_name" then
		return texts.Version(call.on) .. ": add_name(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.NamedVersion.remove" then
		return texts.NamedVersion(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Conflict.settle" then
		return texts.Conflict(call.on) .. ": settle(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Conflict.settle_by_removing" then
		return texts.Conflict(call.on) .. ": settle_by_removing()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Conflicted.finish" then
		return texts.Conflicted(call.on) .. ": finish(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Conflicted.give_up" then
		return texts.Conflicted(call.on) .. ": give_up()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Branch.list_versions" then
		return texts.Branch(call.on) .. ": list_versions(part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.Version))(call.result)
	elseif call.does == "repository.Branch.merge" then
		return texts.Branch(call.on) .. ": merge(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(texts.Merged)(call.result)
	elseif call.does == "repository.Branch.switch_to" then
		return texts.Branch(call.on) .. ": switch_to()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Branch.remove" then
		return texts.Branch(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Branches.list" then
		return texts.Branches(call.on) .. ": list()" .. call_observer.result_text(call_observer.list_text(texts.Branch))(call.result)
	elseif call.does == "repository.Branches.add" then
		return texts.Branches(call.on) .. ": add(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.Branch)(call.result)
	elseif call.does == "repository.NeedsLogin.go_on" then
		return texts.NeedsLogin(call.on) .. ": go_on(" .. call_observer.login_text(call.given) .. ")" .. call_observer.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.get_versions" then
		return texts.Source(call.on) .. ": get_versions()" .. call_observer.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.send_versions" then
		return texts.Source(call.on) .. ": send_versions()" .. call_observer.result_text(texts.Got)(call.result)
	elseif call.does == "repository.Source.remove" then
		return texts.Source(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "repository.Sources.list" then
		return texts.Sources(call.on) .. ": list()" .. call_observer.result_text(call_observer.list_text(texts.Source))(call.result)
	elseif call.does == "repository.Sources.add" then
		return texts.Sources(call.on) .. ": add(" .. texts.NewSource(call.given) .. ")" .. call_observer.result_text(texts.Source)(call.result)
	elseif call.does == "repository.Repository.list_versions" then
		return texts.Repository(call.on) .. ": list_versions(part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.Version))(call.result)
	elseif call.does == "repository.Repository.list_unsaved" then
		return texts.Repository(call.on) .. ": list_unsaved()" .. call_observer.result_text(call_observer.list_text(texts.Change))(call.result)
	elseif call.does == "repository.Repository.list_open_merges" then
		return texts.Repository(call.on) .. ": list_open_merges()" .. call_observer.result_text(call_observer.list_text(texts.Conflicted))(call.result)
	elseif call.does == "repository.Repository.save_version" then
		return texts.Repository(call.on) .. ": save_version(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.save_some" then
		return texts.Repository(call.on) .. ": save_some(" .. texts.SomeToSave(call.given) .. ")" .. call_observer.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.save_parts" then
		return texts.Repository(call.on) .. ": save_parts(" .. texts.PartsToSave(call.given) .. ")" .. call_observer.result_text(texts.Version)(call.result)
	elseif call.does == "repository.Repository.take_in_what_others_saved" then
		return texts.Repository(call.on) .. ": take_in_what_others_saved()" .. call_observer.result_text(texts.Merged)(call.result)
	elseif call.does == "repository.Repository.undo_last" then
		return texts.Repository(call.on) .. ": undo_last()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	else
		return texts.Repository(call.on) .. ": list_names()" .. call_observer.result_text(call_observer.list_text(texts.NamedVersion))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
