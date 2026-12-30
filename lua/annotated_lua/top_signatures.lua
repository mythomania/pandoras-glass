-- The signature of a function that has a body, moved to the top of that from below its `end`: what `is_function(find, { List(Song), String }, { Optional(Song) })` there says, or
-- `is(find, Function({ List(Song), String }, { Optional(Song) }))`. One that is at the top already gets the new form. Only the
-- syntax tree is needed for it. `is(find, Finder)` stays below: the signature is that of Finder, and a function that a local is declared with doesn't know the local.
--
-- top_signatures(source, chunk) -> { edits, moved, left }
--   edits: { from_byte, to_byte, replacement }[] as lua/text/source_edits.lua takes them, in the order of the source
--   moved: { func, call, lines }[]: lines: what stands at the top for it, without the "--: ", the first line first
--   left: { call, why, name }[]: those that can't be moved, each with the reason as text. An arrow has no place for its signature, so what says it isn't among them
-- `local go = function() end` isn't meant if `go` gets another function further down: what is said of that is what the local can have, and stays.
-- A type can't be named at the top if a parameter has the name of the module that it is from; such a function is left.
local children = require("annotated_lua.syntax").children
local deep = require("annotated_lua.deep")
local top_of_body = require("annotated_lua.top_of_body")

-- The longest line that is written if there is a way to make it shorter, as in lua/formatting/repository.lua
local WIDTH = 120

return function(source, chunk)
	local edits, moved, left = {}, {}, {}
	-- Most files say nothing of the kind, and the checker asks for each.
	if not source:find("is_function", 1, true) and not source:find("%f[%w_]is%s*%([^(),]*,%s*Function%s*%(") then
		return { edits = edits, moved = moved, left = left }
	end

	local function text(node)
		return source:sub(node.from, node.to)
	end
	-- What an annotation says, on one line
	local function on_one_line(node)
		return (text(node):gsub("%s*\n%s*%-%-:%s*", " "))
	end
	local function calls_in(annotation)
		local list = {}
		for _, statement in ipairs(annotation and annotation.type == "Annotation" and annotation.statements or {}) do
			local call = statement.type == "CallStatement" and statement.call
			if call and call.callee and call.callee.type == "Name" then
				list[#list + 1] = { statement = statement, call = call, name = call.callee.name, args = call.args }
			end
		end
		return list
	end
	-- The first byte of the line that a byte is on
	local function line_start(at)
		while at > 1 and source:byte(at - 1) ~= 10 do
			at = at - 1
		end
		return at
	end
	local function indentation(at)
		return source:match("^[ \t]*", line_start(at))
	end

	-- The names that types in this text begin with, such as `files` in `files.File`: what a parameter can hide
	local function hidden_by(func, method, written)
		local hides = { self = method and true or nil }
		for _, id in ipairs(func.params) do
			hides[id.name] = true
		end
		for name in written:gsub('"[^"]*"', ""):gmatch("%f[%w_.][%a_][%w_]*") do
			if hides[name] then
				return name
			end
		end
	end

	-- { "is(...)" }, { "returns(...)" } that say what the call of `is_function` does, or nil and why not. said: { [name of a parameter] = type } at the top already
	local function converted(params, results, func, method, said)
		local is_right = params.type == "Table" and #results > 0
		for _, one in ipairs(results) do
			is_right = is_right and one.type == "Table"
		end
		if not is_right then
			return nil, "it isn't written as an is_function is"
		end
		local list, of_params = {}, {}
		for index, item in ipairs(params.items) do
			if item.key then
				return nil, "it isn't written as an is_function is"
			end
			of_params[index] = item.value
		end
		-- Each `is(_, ...)` is of the next parameter with that name.
		local names, has_twice = {}, false
		for _, id in ipairs(func.params) do
			has_twice = has_twice or names[id.name] and said[id.name] ~= nil
			names[id.name] = true
		end
		if has_twice then
			return nil, "two parameters have one name, and its top says something of it"
		end
		local function add(name, node)
			local own = on_one_line(node)
			if said[name] and said[name]:gsub("%s", "") ~= own:gsub("%s", "") then
				return "the annotation at its top says " .. said[name] .. " of '" .. name .. "', and the one below " .. own
			elseif not said[name] then
				list[#list + 1] = "is(" .. name .. ", " .. own .. ")"
			end
		end
		if method then
			local own = table.remove(of_params, 1)
			local class = method.target.object
			if not own then
				return nil, "it says nothing of 'self'"
			elseif on_one_line(own) ~= text(class) or said.self then
				local why = add("self", own)
				if why then return nil, why end
			end
		end
		for index, id in ipairs(func.params) do
			local own = of_params[index]
			if not own or own.type == "Call" and own.callee.name == "Rest" then
				return nil, "it says nothing of '" .. id.name .. "'"
			end
			local why = add(id.name, own)
			if why then return nil, why end
		end
		local further = of_params[#func.params + 1]
		local is_rest = further and further.type == "Call" and further.callee.name == "Rest"
		if func.vararg then
			if not is_rest or #further.args ~= 1 then
				return nil, "it says nothing of '...'"
			end
			local why = add("...", further.args[1])
			if why then return nil, why end
		end
		local stated = {}
		for number, one in ipairs(results) do
			local of_results = {}
			for index, item in ipairs(one.items) do
				of_results[index] = on_one_line(item.value)
			end
			stated[number] = "returns(" .. table.concat(of_results, ", ") .. ")"
		end
		return list, stated, further and not func.vararg and #of_params - #func.params or nil
	end

	-- list: what belongs together, on as few lines as fit
	local function in_lines(list, indent)
		local lines = {}
		for _, one in ipairs(list) do
			local last = lines[#lines]
			if last and #indent + 4 + #last + 2 + #one <= WIDTH then
				lines[#lines] = last .. "; " .. one
			else
				lines[#lines + 1] = one
			end
		end
		return lines
	end

	-- Takes a statement out of an annotation that has it, with its line if nothing else is on that. taken: { [statement] = true }
	local function take_out(annotation, taken)
		local from, to = annotation.from, annotation.to
		local parts, at = {}, from
		for _, statement in ipairs(annotation.statements) do
			if taken[statement] then
				parts[#parts + 1] = source:sub(at, statement.from - 1)
				at = statement.to + 1
			end
		end
		parts[#parts + 1] = source:sub(at, to)
		local lines, is_first = {}, true
		for line in (table.concat(parts, "\0") .. "\n"):gmatch("([^\n]*)\n") do
			-- A \0 is where a statement was. What only parted it from the next one goes with it.
			local has_gap = line:find("%z") ~= nil
			local own = line:gsub("%s*;%s*%z", ""):gsub("%z%s*;%s*", ""):gsub("%z", "")
			if not (own:find("^%s*%-%-:%s*$") or own:find("^%s*$") and has_gap) then
				lines[#lines + 1] = own
			elseif is_first then
				lines.lost_first = true
			end
			is_first = false
		end
		local before = source:sub(line_start(from), from - 1):match("[ \t]*$")
		if #lines == 0 then
			-- The whole line, or what is behind the code on it
			local start = from - #before
			local is_alone = start == 1 or source:sub(start - 1, start - 1) == "\n"
			local rest = source:match("^[^\n]*", to + 1)
			if rest:find("%S") then
				edits[#edits + 1] = { from_byte = from - 1, to_byte = to, replacement = "" }
			else
				edits[#edits + 1] = { from_byte = start - 1, to_byte = math.min(to + #rest + (is_alone and 1 or 0), #source), replacement = "" }
			end
			return
		end
		local whole = table.concat(lines, "\n")
		if lines.lost_first then
			whole = whole:gsub("^%s+", "")
		end
		edits[#edits + 1] = { from_byte = from - 1, to_byte = to, replacement = whole }
	end

	-- What was taken out of each annotation
	local taken_from = {}
	-- What each function gets at its top, as one text
	local written = {}
	-- known: { [name] = { func, statement, method } }: the functions that an annotation can be about. method: the FunctionDecl if it is one
	local function look(annotation, known)
		for _, found in ipairs(calls_in(annotation)) do
			local name = found.args[1] and text(found.args[1]):gsub(":", ".")
			local own = known[name or false]
			local params, results = found.args[2], { unpack(found.args, 3) }
			if found.name == "is" and #found.args == 2 and params.type == "Call" and params.callee.name == "Function" then
				params, results = params.args[1], { unpack(params.args, 2) }
			end
			if own and not own.func.arrow and (found.name == "is_function" or params ~= found.args[2]) then
				local func, statement, method = own.func, own.statement, own.method
				local function leave(why)
					left[#left + 1] = { call = found.call, why = why, name = name }
				end
				local lines, dropped
				local hidden
				local said = {}
				local has_returns = false
				for _, one in ipairs(calls_in(func.body[1])) do
					has_returns = has_returns or one.name == "returns"
					if one.name == "is" and #one.args == 2 then
						said[text(one.args[1])] = on_one_line(one.args[2])
					end
				end
				local list, results, further = converted(params, results, func, method, said)
				if has_returns then
					leave("the function says what it returns already")
				elseif not list then
					leave(results)
				else
					dropped = further
					hidden = hidden_by(func, method, table.concat(list, " "):gsub("%f[%w_]is%([^,]*,", "") .. " " .. table.concat(results, " "))
					lines = in_lines(list, indentation(statement.from) .. "\t")
					for _, line in ipairs(results) do
						lines[#lines + 1] = line
					end
				end
				if hidden then
					leave("its parameter '" .. hidden .. "' hides what a type is named by")
				elseif lines and written[func] and written[func] ~= table.concat(lines, "\n") then
					leave("another annotation says something else of the function")
				elseif lines then
					local is_said_again = written[func] ~= nil
					written[func] = table.concat(lines, "\n")
					moved[#moved + 1] = { func = func, call = found.call, lines = lines, dropped = dropped, name = name }
					if annotation == func.body[1] then
						-- The new lines take its place.
						local indent = "\n" .. indentation(annotation.from) .. "--: "
						edits[#edits + 1] = { from_byte = found.statement.from - 1, to_byte = found.statement.to, replacement = table.concat(lines, indent) }
					else
						taken_from[annotation] = taken_from[annotation] or {}
						taken_from[annotation][found.statement] = true
						for _, edit in ipairs(is_said_again and {} or top_of_body(source, func, statement, lines)) do
							edits[#edits + 1] = edit
						end
					end
				end
			end
		end
	end

	-- The names that something is assigned to. Another local of the same name counts, too: names aren't resolved here.
	local assigned = {}
	local find_assigned
	find_assigned = deep(function(node)
		for _, target in ipairs(node.type == "Assign" and node.targets or node.type == "FunctionDecl" and { node.target } or {}) do
			assigned[target.type == "Name" and target.name or false] = true
		end
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			for _, one in ipairs(value and (value.type and { value } or value) or {}) do
				find_assigned(one)
			end
		end
	end)
	-- What a statement gives a value: the name, and the function if it is one with a body
	local function given(node)
		local kind = node.type
		if kind == "LocalFunction" then
			return text(node.name), { func = node.func, statement = node }
		elseif kind == "FunctionDecl" then
			return text(node.target):gsub(":", "."), { func = node.func, statement = node, method = node.method and node or nil }
		elseif (kind == "Local" or kind == "Assign") and #(node.names or node.targets) == 1 and #node.values == 1 and node.values[1].type == "Function"
			and not (kind == "Local" and assigned[node.names[1].name]) then
			return text((node.names or node.targets)[1]), { func = node.values[1], statement = node }
		end
	end
	local walk
	walk = deep(function(node)
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			local known = {}
			for _, one in ipairs(value and (value.type and { value } or value) or {}) do
				if one.type == "Annotation" then
					look(one, known)
				else
					local name, own = given(one)
					if name then
						known[name] = own
						look(own.func.body[1], { [name] = own })
					else
						for _, target in ipairs(one.type == "Local" and one.names or one.type == "Assign" and one.targets or {}) do
							known[text(target)] = nil
						end
					end
					walk(one)
				end
			end
		end
	end)
	find_assigned(chunk)
	walk(chunk)
	for annotation, taken in pairs(taken_from) do
		take_out(annotation, taken)
	end
	table.sort(edits, function(first, second)
		return first.from_byte < second.from_byte
	end)
	return { edits = edits, moved = moved, left = left }
end
