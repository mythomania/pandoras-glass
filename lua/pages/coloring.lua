-- The colors of programs in a document, by whatever knows their languages (documents.syntax).
--
--   coloring.new(reader_of, arrived) -> colored, for pages.viewing and pages.from_document. reader_of(language): as the document calls it, such as "lua"; nil if nothing here knows it.
--     arrived(): one more can be colored, such as with viewing:restyle()
local documents = require("documents.document")
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

-- Of so many blocks it's kept how they are built.
local MOST = 2000
-- Longer ones are shown as they are (bytes).
local LONGEST = 200000

--: Known = { tree = Optional(syntax.Node) }

function M.new(reader_of, arrived)
	--: is(reader_of, Function({ String }, { Optional(syntax.SyntaxReader) })); is(arrived, Function({}, {}))
	local known, count = {}, 0
	--: is(known, Map(String, Known))
	return function(block)
		--: is(block, documents.Code)
		local language, text = block.language, block.text
		if not language or #text > LONGEST then return nil end
		local key = language .. "\0" .. text
		local own = known[key]
		if own then return own.tree end
		local reader = reader_of(language)
		if not reader then return nil end
		if count >= MOST then known, count = {}, 0 end
		local new = { tree = nil }
		--: is(new, Known)
		known[key], count = new, count + 1
		reader.read(text, function(result)
			--: is(result, results.Result(syntax.Syntax))
			if result.is == "done" then
				-- One that stopped at a mistake has nothing to color.
				if #result.value.tree.nodes == 0 then return end
				new.tree = result.value.tree
				arrived()
			else end
		end)
		return nil
	end
end
--: is_function(M.new, { Function({ String }, { Optional(syntax.SyntaxReader) }), Function({}, {}) }, { Function({ documents.Code }, { Optional(syntax.Node) }) })

return M
