-- The parser of the typechecker for programs that have types themselves, such as lua/documents/lua_syntax.lua, which is handed this.
--
-- parser_of(syntax) -> parser. syntax: syntax.lua
-- parser.read(source) -> the outermost node or nil, the mistake or nil, and the comments that aren't annotations. A node: { type, from, to, name?, nodes }, as in syntax.lua; the function of a declaration isn't a node
--   of its own. name: of a declaration. mistake: { message, from, to }. comments: { kind, from, to }[]
return function(syntax)
local parser = {}

function parser.read(source)
	local chunk, mistake = syntax.parse(source)
	if not chunk then
		return nil, { message = mistake.message, from = mistake.from, to = mistake.to }, {}
	end
	local function convert(node)
		local own = { type = node.type, from = node.from, to = node.to, nodes = {} }
		-- `b` in `a.b`.
		if node.type == "String" and source:find("^[%a_\128-\255]", node.from) then
			own.type = "Name"
		end
		if node.type == "LocalFunction" then
			own.name = node.name.name
		elseif node.type == "FunctionDecl" then
			own.name = source:sub(node.target.from, node.func.from - 1):match("^(.-)%s*$")
		elseif node.type == "Local" then
			own.name = node.names[1].name
		end
		local function add(value)
			if value.type == "Function" and (node.type == "LocalFunction" or node.type == "FunctionDecl") then
				for _, one in ipairs(convert(value).nodes) do
					own.nodes[#own.nodes + 1] = one
				end
			else
				own.nodes[#own.nodes + 1] = convert(value)
			end
		end
		for _, field in ipairs(syntax.children[node.type] or {}) do
			local value = node[field]
			if value and value.type then
				add(value)
			else
				for _, one in ipairs(value or {}) do
					add(one)
				end
			end
		end
		return own
	end
	local comments = {}
	for i = 1, #chunk.kinds do
		local kind = syntax.kind_names[chunk.kinds[i]]
		if kind == "comment" or kind == "long_comment" then
			comments[#comments + 1] = { kind = kind, from = chunk.ends[i - 1] + 1, to = chunk.ends[i] }
		end
	end
	return convert(chunk), nil, comments
end

return parser
end
