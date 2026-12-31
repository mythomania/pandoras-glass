-- Reads the syntax of programs with the command of tree-sitter (https://tree-sitter.github.io). It continues after an error.
--
-- It runs as a program of its own because the library gives one node at a time.
local commands = require("commands.process_runner")
local tree_sitter_command = require("commands.made.tree-sitter")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

--: local Node = syntax.SyntaxNode
-- library_name: The name in the library's functions, such as "lua". parser_library: Runs as part of tree-sitter and can do everything that
-- it can.
-- node_type_by_grammar_name: Such as LUA_NODE_TYPES. Any other name is "other".
--: TreeSitterLanguage = { name = String, library_name = String, parser_library = path_capabilities.PathCapability, node_type_by_grammar_name = Map(String, syntax.SyntaxNodeType) }
-- program: tree-sitter. working_directory: It needs no files there.
--: TreeSitterOptions = { event_loop = results.EventLoop, program = commands.Program, working_directory = path_capabilities.PathCapability, language = TreeSitterLanguage }

local parse = tree_sitter_command.parse

M.LUA_NODE_TYPES = { chunk = "file", function_declaration = "function", function_definition = "function", variable_declaration = "variable", function_call = "call", identifier = "name", string = "text", number = "number", comment = "comment", if_statement = "condition", while_statement = "loop", for_statement = "loop", repeat_statement = "loop", return_statement = "result", block = "block" }
--: is(M.LUA_NODE_TYPES, Map(String, syntax.SyntaxNodeType))
M.PYTHON_NODE_TYPES = { module = "file", function_definition = "function", lambda = "function", class_definition = "type", assignment = "variable", call = "call", identifier = "name", string = "text", integer = "number", float = "number", comment = "comment", if_statement = "condition", conditional_expression = "condition", while_statement = "loop", for_statement = "loop", return_statement = "result", block = "block" }
--: is(M.PYTHON_NODE_TYPES, Map(String, syntax.SyntaxNodeType))

local function parse_output(text, output_parts, node_type_by_grammar_name)
	--: is(text, String); is(output_parts, String); is(node_type_by_grammar_name, Map(String, syntax.SyntaxNodeType))
	--: returns(Optional(syntax.SyntaxTree))
	local line_start_bytes, line_count = { [0] = 0 }, 0
	--: is(line_start_bytes, Map(Number, Number))
	for next_line_position in text:gmatch("\n()") do
		if type(next_line_position) == "number" then
			line_count = line_count + 1
			line_start_bytes[line_count] = next_line_position - 1
		end
	end
	local function get_byte_offset(row, column)
		--: is(row, Optional(String)); is(column, Optional(String))
		--: returns(Number)
		return math.min(#text, (line_start_bytes[tonumber(row) or 0] or #text) + (tonumber(column) or 0))
	end
	local open_nodes, root_node, syntax_errors = {}, nil, {}
	--: is(open_nodes, List(Node)); is(root_node, Optional(Node)); is(syntax_errors, List(syntax.MarkupSyntaxError))
	for line in output_parts:gmatch("[^\n]+") do
		local field_name, grammar_name, start_row, start_column, end_row, end_column, closing_brackets = line:match("^%s*([%w_]*):?%s*%(([%w_]+) %[(%d+), (%d+)%] %- %[(%d+), (%d+)%](%)*)")
		if not grammar_name then
			-- The tree doesn't contain missing tokens. A separate line names only the first one.
			local missing_token, row, column = line:match("^/dev/stdin\t.*%(MISSING (.-) %[(%d+), (%d+)%]")
			if missing_token then
				local missing_byte = get_byte_offset(row, column)
				syntax_errors[#syntax_errors + 1] = { start_byte = missing_byte, end_byte = missing_byte, message = missing_token:gsub('^"(.*)"$', "%1") .. " is missing" }
			end
		else
			local node = { node_type = node_type_by_grammar_name[grammar_name] or "other", grammar_name = grammar_name, start_byte = get_byte_offset(start_row, start_column), end_byte = get_byte_offset(end_row, end_column), name = nil, has_error = false, child_nodes = {} }
			--: is(node, Node)
			local parent_node = open_nodes[#open_nodes]
			if parent_node then
				parent_node.child_nodes[#parent_node.child_nodes + 1] = node
				if field_name == "name" and (parent_node.node_type == "function" or parent_node.node_type == "type") then parent_node.name = text:sub(node.start_byte + 1, node.end_byte) end
				if grammar_name == "ERROR" then
					parent_node.has_error = true
					syntax_errors[#syntax_errors + 1] = { start_byte = node.start_byte, end_byte = node.end_byte, message = "this isn't allowed here" }
				end
			elseif not root_node then
				root_node = node
				-- The root node of tree-sitter doesn't include the spaces at both ends.
				node.start_byte, node.end_byte, node.node_type = 0, #text, "file"
			end
			open_nodes[#open_nodes + 1] = node
			for _ = 1, #(closing_brackets or "") do table.remove(open_nodes) end
		end
	end
	if not root_node then return nil end
	-- The name of a variable is in a nested node.
	local function set_variable_names(node)
		--: is(node, Node)
		--: returns()
		if node.node_type == "variable" then
			local descendant = node
			while descendant do
				local first_child = descendant.child_nodes[1]
				if first_child and first_child.node_type == "name" and not node.name then node.name = text:sub(first_child.start_byte + 1, first_child.end_byte) end
				descendant = first_child
			end
		end
		for _, child_node in ipairs(node.child_nodes) do set_variable_names(child_node) end
	end
	set_variable_names(root_node)
	table.sort(syntax_errors, function(a, b) return a.start_byte < b.start_byte end)
	return { root_node = root_node, syntax_errors = syntax_errors }
end

function M.create_reader(options)
	--: is(options, TreeSitterOptions)
	--: returns(syntax.SyntaxReader)
	local language, event_loop = options.language, options.event_loop
	return { language_name = language.name, parse = function(text, callback)
		--: is(text, String); is(callback, results.ResultCallback(syntax.SyntaxTree))
		local output_parts, error_output_parts = {}, {}
		--: is(output_parts, List(String)); is(error_output_parts, List(String))
		local command_call = parse.call({ parse.lib_path(language.parser_library), parse.lang_name(language.library_name), parse.raw("/dev/stdin") })
		local process, error_message, refusal = options.program:run(command_call, { process_working_directory = options.working_directory, environment = nil, accepts_input = true, allows_network = false, records_file_changes = nil }, {
			on_output = function(output_bytes) output_parts[#output_parts + 1] = output_bytes end, on_stderr = function(output_bytes) error_output_parts[#error_output_parts + 1] = output_bytes end, on_exit = function(exit_status)
				if exit_status.was_stopped then return callback({ discriminator = "stopped" }) end
				-- The exit code is also 1 if the text has a syntax error.
				local syntax_tree = (exit_status.process_exit_code == 0 or exit_status.process_exit_code == 1) and parse_output(text, table.concat(output_parts), language.node_type_by_grammar_name)
				if syntax_tree then return callback(results.success(syntax_tree)) end
				if not exit_status.process_exit_code then return callback({ discriminator = "not now", error_message = "tree-sitter was ended", retry_after_ms = nil }) end
				callback(results.failed(table.concat(error_output_parts):match("^%s*(.-)%s*$") or ""))
			end })
		if not process then
			local failure_reason = error_message or "it can't be started"
			if refusal == "not_now" then return results.deliver_later(event_loop, callback, { discriminator = "not now", error_message = failure_reason, retry_after_ms = nil }) end
			return results.deliver_later(event_loop, callback, results.failed(failure_reason))
		end
		local running_process = process
		running_process:write(text)
		running_process:finish_input()
		return { cancel = function() running_process:stop() end }
	end }
end

return M
