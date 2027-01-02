-- A folder whose versions are kept, by whatever program. What only some can do is Optional (docs/interfaces.md).
--
--   Repository:
--     list_versions(told): the newest first, as far as this folder has gone through them. What has come in from elsewhere at once is one version, where
--       the program keeps it as one
--     list_unsaved(told): each file that isn't as in the newest version, but for those that the program is told to ignore
--     list_open_merges(told): merges that were begun and not finished, also by an earlier run of the program or by somebody else. At most one
--     save_version(description, told): the Version. It has all files as they are now. Fails if nothing has changed since the newest, or if a merge isn't finished
--     save_some(chosen, told): the same, with only these changes of list_unsaved, each with the file as it is by then. The others stay unsaved
--     save_parts(chosen, told): the same, but a file can also be saved as if it had other content, such as only one of two changes in it. The file itself stays
--       as it is. content: nil for the file as it is
--     is_seen_by_others: whether what is saved here is there for all others at once
--     take_in_what_others_saved(told): only where others save into the same place. What isn't saved stays unsaved, and can be in a conflict
--     undo_last(told): takes the last thing back that was done with the repository, whatever it was, and the files with it. Fails if something isn't saved
--     list_names(told): the versions that have a name
--   Version:
--     bring_back(description, told): a new Version, in which all files are as they were in this one, and so are those in the folder. No version is
--       lost by that, so it can be taken back the same way. Fails if something in the folder isn't saved, or if a file that is ignored is in the
--       way. If the files are as they were already, it's the newest version, and there is no new one
--     list_files(told): in no order. Links and what else isn't a file are among them, with where a link leads as content
--     list_changes_since(other, told): what is different in this one. A file with a new name is one that is gone and one that is new: what came from what
--       is a guess in most programs, and a move that is meant is the same in all of them that way
--     add_name(name, told): for good, such as "1.0". Fails if another version has it
--     saved_at_unix_seconds: when it was first saved, wherever that was
--   FileThen: read(told): its content in that version. For a file that isn't saved, that is as it is by then. list_lines(told): who wrote each line that is
--     still there, and with which version; description: its first line
--   Change: before, after: the file in both. nil if it wasn't there, or isn't any more
--   Branches: lines of versions that are kept beside each other
--     add(name, told): it begins with the newest version here, and the folder stays on the branch that it's on. Some programs keep that it was made as a
--       version of its own
--   Branch: is_current: whether what is saved goes there. Those of others, such as "origin/main", are how they were when get_versions was last called
--     switch_to(told): the files become as in its newest version. Fails if something isn't saved or is in the way; nil where nothing can be saved
--     merge(description, told): takes what is in this branch into the current one. Fails if something isn't saved or is in the way. The description isn't
--       used if there is nothing to put together, or if the program keeps no version for that
--     remove(told): fails if versions would be lost by it that are nowhere else
--   Merged.discriminator: "merged": version: the newest now. "nothing new": all was there already. "conflicted": both sides have changed the same, and somebody has to
--     decide. Until then the merge is open, and nothing else can be saved. It stays open if the program ends
--       settle(content, told), settle_by_removing(told): what the file is to be. It can be decided again until the end
--       finish(description, told): the Version. Fails if a conflict isn't settled
--       give_up(told): everything as it was before the merge. nil where that isn't known any more
--   Conflict: before: what both came from; ours, theirs. nil: it wasn't there, or the program doesn't say
--   Sources: other places with versions of the same. get_versions(told): brings what is new there, into branches with the name of the source before
--     theirs; nothing here changes until one of these is merged. send_versions(told): what the current branch has, to the one of the same name. If that has
--     versions that aren't here, it fails, unless the program can keep both side by side there. A program that keeps no names for sources takes the
--     address as the name, whatever is given to add. Got.discriminator: "done"; "needs login": nothing was done, and go_on(login, told) tries it with that
--
--   Once something is being changed, stop() doesn't stop it any more. If a change fails, all files are as they were. What comes from another repository
--   fails everywhere.
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Line = { text = results.Content(String), author_name = String, saved_at_unix_seconds = Number, description = results.Content(String) }
local FileThen = {} --: is_interface(FileThen)
FileThen.path = {} --: is_interface_field(FileThen.path, results.Key(String))
function FileThen.read(on_file_then_read_result)
	--: is(on_file_then_read_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
FileThen.list_lines = {} --: is_interface_field(FileThen.list_lines, Optional(Function({ results.ResultCallback(List(Line)) }, { Running })))
--: Change = { path = results.Key(String), before = Optional(FileThen), after = Optional(FileThen) }
local Version = {} --: is_interface(Version)
Version.key = {} --: is_interface_field(Version.key, results.Key(String))
Version.description = {} --: is_interface_field(Version.description, results.Content(String))
Version.author_name = {} --: is_interface_field(Version.author_name, String)
Version.saved_at_unix_seconds = {} --: is_interface_field(Version.saved_at_unix_seconds, Number)
function Version.bring_back(version_message, on_version_bring_back_result)
	--: is(version_message, results.Content(String))
	--: is(on_version_bring_back_result, results.ResultCallback(Version))
	--: returns(Running)
end
function Version.list_files(on_version_list_files_result)
	--: is(on_version_list_files_result, results.ResultCallback(results.ListPage(FileThen)))
	--: returns(Running)
end
function Version.list_changes_since(earlier_version, on_version_list_changes_since_result)
	--: is(earlier_version, Version)
	--: is(on_version_list_changes_since_result, results.ResultCallback(List(Change)))
	--: returns(Running)
end
Version.add_name = {} --: is_interface_field(Version.add_name, Optional(Function({ String, results.ResultCallback(Nothing) }, { Running })))
local NamedVersion = {} --: is_interface(NamedVersion)
NamedVersion.name = {} --: is_interface_field(NamedVersion.name, results.Key(String))
NamedVersion.version = {} --: is_interface_field(NamedVersion.version, Version)
function NamedVersion.remove(on_named_version_remove_result)
	--: is(on_named_version_remove_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
--: SomeToSave = { description = results.Content(String), changes = List(Change) }
--: PartToSave = { change = Change, content = Optional(results.Content(String)) }
--: PartsToSave = { description = results.Content(String), parts = List(PartToSave) }
local Conflict = {} --: is_interface(Conflict)
Conflict.path = {} --: is_interface_field(Conflict.path, results.Key(String))
Conflict.before = {} --: is_interface_field(Conflict.before, Optional(FileThen))
Conflict.ours = {} --: is_interface_field(Conflict.ours, Optional(FileThen))
Conflict.theirs = {} --: is_interface_field(Conflict.theirs, Optional(FileThen))
function Conflict.settle(resolved_file_content, on_conflict_settle_result)
	--: is(resolved_file_content, results.Content(String))
	--: is(on_conflict_settle_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Conflict.settle_by_removing(on_conflict_settle_by_removing_result)
	--: is(on_conflict_settle_by_removing_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local Conflicted = {} --: is_interface(Conflicted)
Conflicted.discriminator = {} --: is_interface_field(Conflicted.discriminator, "conflicted")
Conflicted.conflicts = {} --: is_interface_field(Conflicted.conflicts, List(Conflict))
function Conflicted.finish(merge_version_message, on_conflicted_finish_result)
	--: is(merge_version_message, results.Content(String))
	--: is(on_conflicted_finish_result, results.ResultCallback(Version))
	--: returns(Running)
end
Conflicted.give_up = {} --: is_interface_field(Conflicted.give_up, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: MergedVersion = { discriminator = "merged", version = Version }
--: NothingNew = { discriminator = "nothing new" }
--: Merged = OneOf(MergedVersion, NothingNew, Conflicted)
local Branch = {} --: is_interface(Branch)
Branch.name = {} --: is_interface_field(Branch.name, results.Key(String))
Branch.is_current = {} --: is_interface_field(Branch.is_current, Boolean)
function Branch.list_versions(on_branch_list_versions_result)
	--: is(on_branch_list_versions_result, results.ResultCallback(results.ListPage(Version)))
	--: returns(Running)
end
function Branch.merge(merge_version_message, on_branch_merge_result)
	--: is(merge_version_message, results.Content(String))
	--: is(on_branch_merge_result, results.ResultCallback(Merged))
	--: returns(Running)
end
Branch.switch_to = {} --: is_interface_field(Branch.switch_to, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Branch.remove = {} --: is_interface_field(Branch.remove, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
local Branches = {} --: is_interface(Branches)
function Branches.list(on_branches_list_result)
	--: is(on_branches_list_result, results.ResultCallback(List(Branch)))
	--: returns(Running)
end
function Branches.add(new_branch_name, on_branches_add_result)
	--: is(new_branch_name, String)
	--: is(on_branches_add_result, results.ResultCallback(Branch))
	--: returns(Running)
end
--: GotAll = { discriminator = "done" }
local NeedsLogin = {} --: is_interface(NeedsLogin)
NeedsLogin.discriminator = {} --: is_interface_field(NeedsLogin.discriminator, "needs login")
NeedsLogin.for_what = {} --: is_interface_field(NeedsLogin.for_what, String)
function NeedsLogin.go_on(repository_credentials, on_needs_login_go_on_result)
	--: is(repository_credentials, results.Credentials)
	--: is(on_needs_login_go_on_result, results.ResultCallback(Got))
	--: returns(Running)
end
--: Got = OneOf(GotAll, NeedsLogin)
local Source = {} --: is_interface(Source)
Source.name = {} --: is_interface_field(Source.name, results.Key(String))
Source.address = {} --: is_interface_field(Source.address, String)
function Source.get_versions(on_source_get_versions_result)
	--: is(on_source_get_versions_result, results.ResultCallback(Got))
	--: returns(Running)
end
function Source.send_versions(on_source_send_versions_result)
	--: is(on_source_send_versions_result, results.ResultCallback(Got))
	--: returns(Running)
end
Source.remove = {} --: is_interface_field(Source.remove, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: NewSource = { name = String, address = String }
local Sources = {} --: is_interface(Sources)
function Sources.list(on_sources_list_result)
	--: is(on_sources_list_result, results.ResultCallback(List(Source)))
	--: returns(Running)
end
Sources.add = {} --: is_interface_field(Sources.add, Optional(Function({ NewSource, results.ResultCallback(Source) }, { Running })))
local Repository = {} --: is_interface(Repository)
Repository.is_seen_by_others = {} --: is_interface_field(Repository.is_seen_by_others, Boolean)
function Repository.list_versions(on_repository_list_versions_result)
	--: is(on_repository_list_versions_result, results.ResultCallback(results.ListPage(Version)))
	--: returns(Running)
end
function Repository.list_unsaved(on_repository_list_unsaved_result)
	--: is(on_repository_list_unsaved_result, results.ResultCallback(List(Change)))
	--: returns(Running)
end
function Repository.list_open_merges(on_repository_list_open_merges_result)
	--: is(on_repository_list_open_merges_result, results.ResultCallback(List(Conflicted)))
	--: returns(Running)
end
function Repository.save_version(version_message, on_repository_save_version_result)
	--: is(version_message, results.Content(String))
	--: is(on_repository_save_version_result, results.ResultCallback(Version))
	--: returns(Running)
end
function Repository.save_some(selected_files_to_save, on_repository_save_some_result)
	--: is(selected_files_to_save, SomeToSave)
	--: is(on_repository_save_some_result, results.ResultCallback(Version))
	--: returns(Running)
end
Repository.save_parts = {} --: is_interface_field(Repository.save_parts, Optional(Function({ PartsToSave, results.ResultCallback(Version) }, { Running })))
Repository.take_in_what_others_saved = {} --: is_interface_field(Repository.take_in_what_others_saved, Optional(Function({ results.ResultCallback(Merged) }, { Running })))
Repository.undo_last = {} --: is_interface_field(Repository.undo_last, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Repository.list_names = {} --: is_interface_field(Repository.list_names, Optional(Function({ results.ResultCallback(List(NamedVersion)) }, { Running })))
Repository.branches = {} --: is_interface_field(Repository.branches, Optional(Branches))
Repository.sources = {} --: is_interface_field(Repository.sources, Optional(Sources))

M.FileThen, M.Version, M.NamedVersion, M.Conflict, M.Conflicted, M.Branch, M.Branches, M.NeedsLogin, M.Source, M.Sources, M.Repository = FileThen, Version, NamedVersion, Conflict, Conflicted, Branch, Branches, NeedsLogin, Source, Sources, Repository
M.repository_interface_function_effects = {
	[FileThen.read] = { changes_nothing_observable = true },
	[FileThen.list_lines] = { changes_nothing_observable = true },
	[Version.list_files] = { changes_nothing_observable = true },
	[Version.list_changes_since] = { changes_nothing_observable = true },
	[NamedVersion.remove] = { is_safe_to_repeat = true },
	[Conflict.settle] = { is_safe_to_repeat = true },
	[Conflict.settle_by_removing] = { is_safe_to_repeat = true },
	[Conflicted.give_up] = { destroys_irrecoverably = true },
	[Branch.list_versions] = { changes_nothing_observable = true },
	[Branch.switch_to] = { is_safe_to_repeat = true },
	[Branch.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Branches.list] = { changes_nothing_observable = true },
	[Source.remove] = { is_safe_to_repeat = true },
	[Sources.list] = { changes_nothing_observable = true },
	[Repository.list_versions] = { changes_nothing_observable = true },
	[Repository.list_unsaved] = { changes_nothing_observable = true },
	[Repository.list_open_merges] = { changes_nothing_observable = true },
	[Repository.undo_last] = { destroys_irrecoverably = true },
	[Repository.list_names] = { changes_nothing_observable = true },
}
--: is(M.repository_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
