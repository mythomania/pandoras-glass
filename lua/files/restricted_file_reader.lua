-- Reads files and directories below the directories that it was constructed for, and nothing else.
-- All paths are absolute. Links are followed. A path that is outside of those directories, or leads out of them through a link, returns PermissionDenied.
local failures = require("failures")
local results = require("results")

local M = {}

--: PathNotFound = { discriminator = "path not found" }
M.path_not_found = { discriminator = "path not found" } --: is(M.path_not_found, PathNotFound)
--: RestrictedFileReadError = OneOf(failures.AccessRevoked, failures.PermissionDenied, failures.RequestRejected, PathNotFound)
-- file_modified_at_unix_seconds: with its fraction, so that two changes within one second differ.
--: RestrictedFileStatus = { is_restricted_path_directory = Boolean, file_size_bytes = Number, file_modified_at_unix_seconds = Number }

local RestrictedFileReader = {} --: is_interface(RestrictedFileReader)
function RestrictedFileReader.read_restricted_file_bytes(readable_file_path)
	--: is(readable_file_path, String)
	--: returns(results.Content(String), Nil)
	--: returns(Nil, RestrictedFileReadError)
end
-- Returns fewer bytes if the file is shorter.
function RestrictedFileReader.read_first_file_bytes(readable_file_path, max_read_byte_count)
	--: is(readable_file_path, String); is(max_read_byte_count, Number)
	--: returns(results.Content(String), Nil)
	--: returns(Nil, RestrictedFileReadError)
end
function RestrictedFileReader.list_directory_entry_names(readable_directory_path)
	--: is(readable_directory_path, String)
	--: returns(List(String), Nil)
	--: returns(Nil, RestrictedFileReadError)
end
function RestrictedFileReader.find_restricted_file_status(readable_path)
	--: is(readable_path, String)
	--: returns(RestrictedFileStatus, Nil)
	--: returns(Nil, RestrictedFileReadError)
end
-- Returns the path without links.
function RestrictedFileReader.resolve_path_links(readable_path)
	--: is(readable_path, String)
	--: returns(String, Nil)
	--: returns(Nil, RestrictedFileReadError)
end
-- Returns the address that a browser noted that the file was downloaded from, or "" if none is noted.
function RestrictedFileReader.find_download_origin_url(readable_file_path)
	--: is(readable_file_path, String)
	--: returns(String, Nil)
	--: returns(Nil, RestrictedFileReadError)
end

--: RestrictedFileReaderDependency = { restricted_file_reader = RestrictedFileReader }
M.RestrictedFileReader = RestrictedFileReader
M.restricted_file_reader_function_effects = {
	[RestrictedFileReader.read_restricted_file_bytes] = { changes_nothing_observable = true },
	[RestrictedFileReader.read_first_file_bytes] = { changes_nothing_observable = true },
	[RestrictedFileReader.list_directory_entry_names] = { changes_nothing_observable = true },
	[RestrictedFileReader.find_restricted_file_status] = { changes_nothing_observable = true },
	[RestrictedFileReader.resolve_path_links] = { changes_nothing_observable = true },
	[RestrictedFileReader.find_download_origin_url] = { changes_nothing_observable = true },
}
--: is(M.restricted_file_reader_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
