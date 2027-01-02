-- Text files that are saved together as versions, each with the version or versions that it was made from. Nothing that was saved changes or goes.
-- Functions can wait, so they are called from a task (lua/coroutine_tasks.lua).
local failures = require("failures")
local results = require("results")

local M = {}

-- A relative path, such as "layers/everywhere/gtk.toml", without empty, "." or ".." parts.
--: TextFileByPath = Map(String, results.Content(String))
-- parent_text_file_version_ids: none for the first version, two for one that joins two others.
--: TextFileVersion = { text_file_version_id = String, parent_text_file_version_ids = List(String), text_file_version_description = results.Content(String), text_file_version_author = String, text_file_version_saved_at_unix_seconds = Number }
-- expected_newest_version_id: "" if there is no version yet.
-- joined_version_id: another version that this one is made from too.
--: TextFileVersionRequest = { expected_newest_version_id = String, replaced_text_files = TextFileByPath, removed_text_file_paths = List(String), requested_version_description = String, joined_version_id = Optional(String) }

--: TextFileStorageError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected)
-- saved_text_file_version_id: nil if nothing was saved, because another version than the expected one is the newest.
--: TextFileVersionSaveOutcome = { saved_text_file_version_id = Optional(String) }
--: NewestVersionReplacementOutcome = OneOf("newest version replaced", "newest version outdated")

local VersionedTextFiles = {} --: is_interface(VersionedTextFiles)
-- Returns "" if there is no version yet.
function VersionedTextFiles.find_newest_text_file_version_id()
	--: returns(String, Nil)
	--: returns(Nil, TextFileStorageError)
end
-- path_prefixes: each a path, a directory with "/" at its end, or "" for all files. Returns the files whose paths are one of these or lie below one, and none for the version "".
function VersionedTextFiles.read_text_files_of_version(read_version_id, path_prefixes)
	--: is(read_version_id, String); is(path_prefixes, List(String))
	--: returns(TextFileByPath, Nil)
	--: returns(Nil, TextFileStorageError)
end
-- Starts with this version and goes on with those that it was made from, the newest first.
function VersionedTextFiles.list_text_file_versions(first_listed_version_id, max_listed_version_count)
	--: is(first_listed_version_id, String); is(max_listed_version_count, Number)
	--: returns(List(TextFileVersion), Nil)
	--: returns(Nil, TextFileStorageError)
end
-- Saves all changes as one version or none, and returns once a power cut can't undo it.
function VersionedTextFiles.save_text_file_version(text_file_version_request)
	--: is(text_file_version_request, TextFileVersionRequest)
	--: returns(TextFileVersionSaveOutcome, Nil)
	--: returns(Nil, TextFileStorageError)
end

-- Exchanges versions with copies of the same files elsewhere, such as on another computer. remote_copy_name: of a copy that was set up before.
local TextFileVersionExchange = {} --: is_interface(TextFileVersionExchange)
-- Returns the ID of the newest version of the copy, which can be read from then on. Returns "" if it has none.
function TextFileVersionExchange.fetch_newest_version_of_copy(fetched_remote_copy_name)
	--: is(fetched_remote_copy_name, String)
	--: returns(String, Nil)
	--: returns(Nil, TextFileStorageError)
end
-- Makes the newest version here the newest one of the copy. "newest version outdated": nothing was sent, because the copy has a version which the newest one here wasn't made from.
function TextFileVersionExchange.send_newest_version_to_copy(updated_remote_copy_name)
	--: is(updated_remote_copy_name, String)
	--: returns(NewestVersionReplacementOutcome, Nil)
	--: returns(Nil, TextFileStorageError)
end
-- The newest versions that both were made from. There can be several, and none if the two began separately.
function TextFileVersionExchange.list_newest_common_version_ids(first_compared_version_id, second_compared_version_id)
	--: is(first_compared_version_id, String); is(second_compared_version_id, String)
	--: returns(List(String), Nil)
	--: returns(Nil, TextFileStorageError)
end
-- Makes a version that was made from the newest one the newest one. "newest version outdated": nothing has changed, because version_id_before_advance isn't the newest one.
function TextFileVersionExchange.advance_to_text_file_version(version_id_before_advance, advanced_version_id)
	--: is(version_id_before_advance, String); is(advanced_version_id, String)
	--: returns(NewestVersionReplacementOutcome, Nil)
	--: returns(Nil, TextFileStorageError)
end

M.VersionedTextFiles, M.TextFileVersionExchange = VersionedTextFiles, TextFileVersionExchange
M.versioned_text_file_function_effects = {
	[VersionedTextFiles.find_newest_text_file_version_id] = { changes_nothing_observable = true },
	[VersionedTextFiles.read_text_files_of_version] = { changes_nothing_observable = true, always_returns_same_result = true },
	[VersionedTextFiles.list_text_file_versions] = { changes_nothing_observable = true, always_returns_same_result = true },
	[VersionedTextFiles.save_text_file_version] = { is_safe_to_repeat = true },
	[TextFileVersionExchange.fetch_newest_version_of_copy] = { is_safe_to_repeat = true },
	[TextFileVersionExchange.send_newest_version_to_copy] = { is_safe_to_repeat = true },
	[TextFileVersionExchange.list_newest_common_version_ids] = { changes_nothing_observable = true, always_returns_same_result = true },
	[TextFileVersionExchange.advance_to_text_file_version] = { is_safe_to_repeat = true },
}
--: is(M.versioned_text_file_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
