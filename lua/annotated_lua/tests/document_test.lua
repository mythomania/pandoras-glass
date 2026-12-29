-- document_test.lua [fill]: the programs in docs/types.md. What the checker prints for one is in the block after it; one
-- without such a block is accepted, and runs. One that begins with "-- name.lua" is a file that those after it can
-- require. fill: prints the document with what is printed now.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

local fill = outside.arguments[1] == "fill"
local document = outside.read(outside.directory .. "../../docs/types.md")
local programs, failures, files = 0, 0, {}
local parts, position = {}, 1
while true do
	local from, to, source = document:find("\n```lua\n(.-\n)```\n", position)
	if not from then
		break
	end
	local _, last, wanted = document:find("^```\n(.-)```\n", to + 1)
	local sources = { main = source }
	for name, text in pairs(files) do
		sources[name] = text
	end
	local name = source:match("^%-%- ([%w_]+)%.lua\n")
	if name then
		files[name] = source
	end
	local outcome = run(sources)
	local found = outcome.broken or outcome.crash or outcome.failed or #outcome.errors > 0 and outcome.text .. "\n" or ""
	found = found:gsub("\n+$", "\n")
	programs = programs + 1
	if found ~= (wanted or "") then
		failures = failures + 1
		if not fill then
			outside.print("FAIL:\n" .. source .. "expected\n" .. (wanted or "") .. "but this is printed:\n" .. found)
		end
	end
	parts[#parts + 1] = document:sub(position, to) .. ((wanted or found ~= "") and "```\n" .. found .. "```\n" or "")
	position = last and last + 1 or to + 1
	-- The next block can begin right here.
	position = position - 1
	parts[#parts] = parts[#parts]:sub(1, -2)
end
if fill then
	outside.print((table.concat(parts) .. document:sub(position)):sub(1, -2))
else
	outside.print(("%d programs in the document, %d failures"):format(programs, failures))
end
return failures == 0 and programs > 0
