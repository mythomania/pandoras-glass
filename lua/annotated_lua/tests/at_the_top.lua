-- at_the_top(outside) -> move(source) -> the same program with the signatures of its functions at the top of their bodies, as move_signatures.lua writes them. So what the
-- random programs show of the checker goes for that, too.
local syntax = require("annotated_lua.syntax")
local top_signatures = require("annotated_lua.top_signatures")

return function(outside)
	local source_edits = outside.library("text.source_edits")
	return function(source)
		local chunk = syntax.parse(source)
		-- Some are made with a mistake that no parser takes.
		return chunk and assert(source_edits.apply(source, top_signatures(source, chunk).edits)) or source
	end
end
