-- Changes to a file as programs write them, as what went and what came, without the lines around it.
--
--   patches.parts(lines) -> a list of session.Part. lines: those of a unified diff, each with " ", "-", "+", or "@@" and "\" at its beginning
--   patches.parts_of_text(text): the same of one text
local sessions = require("agent_sessions.session")

local M = {}

function M.parts(lines)
	--: is(lines, List(String))
	local all, old, new = {}, {}, {}
	--: is(all, List(sessions.Part)); is(old, List(String)); is(new, List(String))
	local function finish()
		if #old == 0 and #new == 0 then return end
		all[#all + 1] = { old_text = table.concat(old), new_text = table.concat(new) }
		old, new = {}, {}
	end
	for _, line in ipairs(lines) do
		local mark = line:sub(1, 1)
		if mark == "-" then old[#old + 1] = line:sub(2) .. "\n"
		elseif mark == "+" then new[#new + 1] = line:sub(2) .. "\n"
		elseif mark ~= "\\" then finish() end
	end
	finish()
	return all
end
--: is_function(M.parts, { List(String) }, { List(sessions.Part) })

function M.parts_of_text(text)
	--: is(text, String)
	local lines, is_inside = {}, false
	--: is(lines, List(String))
	for line in (text:find("\n$") and text or text .. "\n"):gmatch("([^\n]*)\n") do
		-- Before the first "@@" there can be the names of the files, which begin with "---" and "+++".
		if line:find("^@@") then is_inside = true end
		if is_inside then lines[#lines + 1] = line end
	end
	return M.parts(lines)
end
--: is_function(M.parts_of_text, { String }, { List(sessions.Part) })

return M
