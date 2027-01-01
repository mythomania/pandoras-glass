-- Provides the syntax trees of code blocks to pages.document_view and pages.from_document.
local documents = require("documents.document")
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

local MAX_CACHED_TREES = 2000
-- Longer code isn't highlighted.
local MAX_CODE_BYTES = 200000

-- tree: nil until the code is parsed.
--: CachedTree = { tree = Optional(syntax.SyntaxNode) }

-- Returns a function that returns the syntax tree of a code block, or nil if it isn't known or not yet.
-- find_syntax_reader: returns the reader for a language as the document names it, such as "lua".
-- on_tree_available: called when a tree that was nil before is available.
function M.create(find_syntax_reader, on_tree_available)
	--: is(find_syntax_reader, Function({ String }, { Optional(syntax.SyntaxReader) })); is(on_tree_available, Function({}, {}))
	--: returns(Function({ documents.CodeBlock }, { Optional(syntax.SyntaxNode) }))
	local cached_trees, count = {}, 0
	--: is(cached_trees, Map(String, CachedTree))
	return function(code)
		--: is(code, documents.CodeBlock)
		local language, text = code.language, code.text
		if not language or #text > MAX_CODE_BYTES then return nil end
		local key = language .. "\0" .. text
		local cached_tree = cached_trees[key]
		if cached_tree then return cached_tree.tree end
		local syntax_reader = find_syntax_reader(language)
		if not syntax_reader then return nil end
		if count >= MAX_CACHED_TREES then cached_trees, count = {}, 0 end
		local new_cached_tree = { tree = nil }
		--: is(new_cached_tree, CachedTree)
		cached_trees[key], count = new_cached_tree, count + 1
		syntax_reader.parse(text, function(result)
			--: is(result, results.Result(syntax.SyntaxTree))
			if result.discriminator == "done" then
				-- After a syntax error, the tree is empty.
				if #result.value.root_node.child_nodes == 0 then return end
				new_cached_tree.tree = result.value.root_node
				on_tree_available()
			else end
		end)
		return nil
	end
end

return M
