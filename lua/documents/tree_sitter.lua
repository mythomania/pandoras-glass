-- How programs are built, by tree-sitter (https://tree-sitter.github.io), which knows a language by a library made from its grammar.
--
--   tree_sitter.reader({ tools, program, place, language }) -> a syntax.SyntaxReader. program: tree-sitter. place: where it runs; it needs nothing there
--     language: { name, called, parser, kinds }: called: as the library calls it, such as "lua". parser: the place of the library: it runs as a part of tree-sitter, and can do all that this can. kinds: what the names
--     in the grammar mean, such as tree_sitter.LUA or tree_sitter.PYTHON: what isn't there is "other"
--
-- It goes on after a mistake. It's a program of its own and not a library in this one, as its library gives one node at a time.
local commands = require("commands.process_runner")
local made = require("commands.made.tree-sitter")
local places = require("commands.path_capabilities")
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

--: local Node = syntax.Node
--: Language = { name = String, called = String, parser = places.PathCapability, kinds = Map(String, syntax.What) }
--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, language = Language }

local parse = made.parse

M.LUA = { chunk = "file", function_declaration = "function", function_definition = "function", variable_declaration = "variable", function_call = "call", identifier = "name", string = "text", number = "number", comment = "comment", if_statement = "condition", while_statement = "loop", for_statement = "loop", repeat_statement = "loop", return_statement = "result", block = "block" }
--: is(M.LUA, Map(String, syntax.What))
M.PYTHON = { module = "file", function_definition = "function", lambda = "function", class_definition = "type", assignment = "variable", call = "call", identifier = "name", string = "text", integer = "number", float = "number", comment = "comment", if_statement = "condition", conditional_expression = "condition", while_statement = "loop", for_statement = "loop", return_statement = "result", block = "block" }
--: is(M.PYTHON, Map(String, syntax.What))

local function read_tree(text, output, kinds)
	--: is(text, String); is(output, String); is(kinds, Map(String, syntax.What))
	--: returns(Optional(syntax.Syntax))
	local starts, count = { [0] = 0 }, 0
	--: is(starts, Map(Number, Number))
	for at in text:gmatch("\n()") do
		if type(at) == "number" then
			count = count + 1
			starts[count] = at - 1
		end
	end
	local function byte_of(row, column)
		--: is(row, Optional(String)); is(column, Optional(String))
		--: returns(Number)
		return math.min(#text, (starts[tonumber(row) or 0] or #text) + (tonumber(column) or 0))
	end
	local open, top, problems = {}, nil, {}
	--: is(open, List(Node)); is(top, Optional(Node)); is(problems, List(syntax.Problem))
	for line in output:gmatch("[^\n]+") do
		local role, kind, from_row, from_column, to_row, to_column, ends = line:match("^%s*([%w_]*):?%s*%(([%w_]+) %[(%d+), (%d+)%] %- %[(%d+), (%d+)%](%)*)")
		if not kind then
			-- What is missing isn't in the tree, but in the line about it, and only the first of them.
			local what, row, column = line:match("^/dev/stdin\t.*%(MISSING (.-) %[(%d+), (%d+)%]")
			if what then
				local at = byte_of(row, column)
				problems[#problems + 1] = { from_byte = at, to_byte = at, message = what:gsub('^"(.*)"$', "%1") .. " is missing" }
			end
		else
			local node = { node_type = kinds[kind] or "other", called = kind, from_byte = byte_of(from_row, from_column), to_byte = byte_of(to_row, to_column), name = nil, is_wrong = false, nodes = {} }
			--: is(node, Node)
			local above = open[#open]
			if above then
				above.nodes[#above.nodes + 1] = node
				if role == "name" and (above.node_type == "function" or above.node_type == "type") then above.name = text:sub(node.from_byte + 1, node.to_byte) end
				if kind == "ERROR" then
					above.is_wrong = true
					problems[#problems + 1] = { from_byte = node.from_byte, to_byte = node.to_byte, message = "this isn't allowed here" }
				end
			elseif not top then
				top = node
				-- It leaves out what is empty at both ends.
				node.from_byte, node.to_byte, node.node_type = 0, #text, "file"
			end
			open[#open + 1] = node
			for _ = 1, #(ends or "") do table.remove(open) end
		end
	end
	if not top then return nil end
	-- Of a variable the name stands deeper.
	local function name(node)
		--: is(node, Node)
		--: returns()
		if node.node_type == "variable" then
			local at = node
			while at do
				local first = at.nodes[1]
				if first and first.node_type == "name" and not node.name then node.name = text:sub(first.from_byte + 1, first.to_byte) end
				at = first
			end
		end
		for _, one in ipairs(node.nodes) do name(one) end
	end
	name(top)
	table.sort(problems, function(a, b) return a.from_byte < b.from_byte end)
	return { tree = top, problems = problems }
end

function M.reader(options)
	--: is(options, Options)
	--: returns(syntax.SyntaxReader)
	local language, tools = options.language, options.tools
	return { language_name = language.name, read = function(text, told)
		--: is(text, String); is(told, results.ResultCallback(syntax.Syntax))
		local output, said = {}, {}
		--: is(output, List(String)); is(said, List(String))
		local call = parse.call({ parse.lib_path(language.parser), parse.lang_name(language.called), parse.raw("/dev/stdin") })
		local run, why, refusal = options.program:run(call, { process_working_directory = options.place, environment = nil, accepts_input = true, allows_network = false, records_file_changes = nil }, {
			on_output = function(bytes) output[#output + 1] = bytes end, on_stderr = function(bytes) said[#said + 1] = bytes end, on_exit = function(ending)
				if ending.was_stopped then return told({ discriminator = "stopped" }) end
				-- It returns 1 also when there is a mistake in the text.
				local read = (ending.process_exit_code == 0 or ending.process_exit_code == 1) and read_tree(text, table.concat(output), language.kinds)
				if read then return told(results.success(read)) end
				if not ending.process_exit_code then return told({ discriminator = "not now", error_message = "tree-sitter was ended", retry_after_ms = nil }) end
				told(results.failed(table.concat(said):match("^%s*(.-)%s*$") or ""))
			end })
		if not run then
			local reason = why or "it can't be started"
			if refusal == "not_now" then return results.deliver_later(tools, told, { discriminator = "not now", error_message = reason, retry_after_ms = nil }) end
			return results.deliver_later(tools, told, results.failed(reason))
		end
		local running = run
		running:write(text)
		running:finish_input()
		return { cancel = function() running:stop() end }
	end }
end

return M
