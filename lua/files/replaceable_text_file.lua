-- Access to one text file that other programs write too, such as a configuration file. Replacing its content never leaves it half-written and never loses what another program wrote.
local failures = require("failures")
local results = require("results")

local M = {}

-- resolved_text_file_path: without symbolic links, for display.
-- text_file_content: nil if the file doesn't exist.
--: TextFileState = { resolved_text_file_path = String, text_file_content = Optional(results.Content(String)) }
-- The file isn't in the expected state, so it wasn't replaced.
--: TextFileStateOutdated = { discriminator = "text file state outdated" }
M.text_file_state_outdated = { discriminator = "text file state outdated" } --: is(M.text_file_state_outdated, TextFileStateOutdated)
-- Another program wrote the file several times while it was replaced. The file has one of the versions, and the file at kept_text_file_path the other.
--: TextFileReplacementInterrupted = { discriminator = "text file replacement interrupted", kept_text_file_path = String }
--: TextFileReplacementError = OneOf(failures.AccessRevoked, failures.PermissionDenied, failures.RequestRejected, TextFileStateOutdated, TextFileReplacementInterrupted)
--: TextFileReadError = OneOf(failures.AccessRevoked, failures.PermissionDenied, failures.RequestRejected)

local ReplaceableTextFile = {} --: is_interface(ReplaceableTextFile)
function ReplaceableTextFile.read_text_file_state()
	--: returns(TextFileState, Nil)
	--: returns(Nil, TextFileReadError)
end
-- Returns the error that replacing the file would have now, without changing anything.
function ReplaceableTextFile.check_text_file_replacement()
	--: returns(True, Nil)
	--: returns(Nil, TextFileReadError)
end
-- Creates the file if it doesn't exist. Nothing has changed if this returns an error, except for TextFileReplacementInterrupted.
function ReplaceableTextFile.replace_text_file_content(expected_text_file_state, new_text_file_content)
	--: is(expected_text_file_state, TextFileState); is(new_text_file_content, results.Content(String))
	--: returns(True, Nil)
	--: returns(Nil, TextFileReplacementError)
end

M.ReplaceableTextFile = ReplaceableTextFile
M.replaceable_text_file_function_effects = {
	[ReplaceableTextFile.read_text_file_state] = { changes_nothing_observable = true },
	[ReplaceableTextFile.check_text_file_replacement] = { changes_nothing_observable = true },
}
--: is(M.replaceable_text_file_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
