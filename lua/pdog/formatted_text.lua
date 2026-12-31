-- For the tools that write Lua: loadfile("lua/pdog/formatted_text.lua")(root) -> formatted(text) -> the text as the style of
-- lua/pdog/conventions.lua has it, or as it is while formatting is off there. Loaded before lua/sandbox.lua, which takes string.dump away;
-- formatting needs it to compare the bytecode.
local ROOT = ...
local dump = assert(string.dump, "it was loaded after lua/sandbox.lua")
local format

return function(text)
	local sandbox = dofile(ROOT .. "/lua/sandbox.lua")
	local library = sandbox.modules(ROOT .. "/lua/")
	local settings = library.require("pdog.conventions").formatting
	if not settings.is_on then return text end
	if not format then
		local function compile(source)
			local code, why = load(source, "=source", "t", {})
			if not code then return nil, why end
			return dump(code, "sd")
		end
		local faults
		format, faults = library.require("formatting.formatter").create_formatter({ syntax_tree_reader = library.require("annotated_lua.flat"), compile_to_bytecode = compile }, library.require(settings.style))
		if not format then error(faults[1].message, 0) end
	end
	local edits, result = format.list_edits(text)
	return edits and result or error(result, 0)
end
