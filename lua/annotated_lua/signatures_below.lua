-- signatures_below(source, chunk) -> an error for each signature that top_signatures.lua finds below its function, in the form of source_file.lua, without a file. In addition:
--   help: the lines to write instead. fix?: { title, edits }: moves all of the file's that can be moved, with the edits of top_signatures.lua
local messages = require("annotated_lua.messages")
local top_signatures = require("annotated_lua.top_signatures")

return function(source, chunk)
	local found, errors = top_signatures(source, chunk), {}
	local fix = #found.edits > 0 and { title = messages.move_signatures(#found.moved), edits = found.edits } or nil
	local function add(one, lines, why, own_fix)
		local message, help = messages.signature_below(one.name, lines, why)
		errors[#errors + 1] = { from = one.call.from, to = one.call.to, message = message, help = help, fix = own_fix }
	end
	for _, one in ipairs(found.moved) do
		add(one, one.lines, nil, fix)
	end
	for _, one in ipairs(found.left) do
		add(one, nil, one.why, nil)
	end
	return errors
end
