-- parse.lua [--tree] <file>...: prints the syntax errors of the files, or also the trees of those without one.
local syntax = dofile(os.getenv("CHECK") .. "/syntax.lua")
local show_tree = arg[1] == "--tree"

-- The line and column of a byte, both counted from 1, with the line ends of LuaJIT.
local function place(source, position)
	local line, start = 1, 1
	while true do
		local at = source:find("[\r\n]", start)
		if not at or at >= position then
			return line .. ":" .. position - start + 1
		end
		local pair = source:sub(at, at + 1)
		start = at + ((pair == "\r\n" or pair == "\n\r") and 2 or 1)
		line = line + 1
	end
end

local function print_node(node, label, indent)
	local fields, parts = {}, {}
	for name, value in pairs(node) do
		if type(value) ~= "table" and name ~= "type" and name ~= "from" and name ~= "to" and value ~= false then
			fields[#fields + 1] = name
		end
	end
	table.sort(fields)
	for index, name in ipairs(fields) do
		local value = node[name]
		local shown = type(value) == "string" and ("%q"):format(value) or tostring(value)
		parts[index] = " " .. name .. (value == true and "" or "=" .. shown)
	end
	print(indent .. label .. node.type .. " " .. node.from .. "-" .. node.to .. table.concat(parts))
	for _, field in ipairs(syntax.children[node.type]) do
		local value = node[field]
		if value and value.type then
			print_node(value, field .. ": ", indent .. "  ")
		elseif value then
			for index = 1, #value do
				print_node(value[index], field .. "[" .. index .. "]: ", indent .. "  ")
			end
		end
	end
end

local failed = false
for index = show_tree and 2 or 1, #arg do
	local file = assert(io.open(arg[index], "rb"))
	local source = file:read("*a")
	file:close()
	local chunk, problem = syntax.parse(source)
	if not chunk then
		failed = true
		local opener = problem.opener and " (opened at " .. place(source, problem.opener) .. ")" or ""
		io.stderr:write(arg[index], ":", place(source, problem.from), ": ", problem.message, opener, "\n")
	elseif show_tree then
		print_node(chunk, "", "")
	end
end
os.exit(failed and 1 or 0)
