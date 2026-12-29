-- The types that a program writes with `is`, and the same program without some of them. What is left keeps its place.
local children = require("annotated_lua.syntax").children
local parse = require("annotated_lua.syntax").parse

local written = {}

-- written.find(sources) -> { file, from, to, annotation, count }[], in the order of the text. sources: as in both.lua
-- annotation: where the comment starts; count: how many statements are in it
function written.find(sources)
	local list = {}
	for file, source in pairs(sources) do
		local function walk(node)
			if node.type == "Annotation" then
				for _, statement in ipairs(node.statements) do
					local call = statement.type == "CallStatement" and statement.call
					if call and call.callee and call.callee.name == "is" and #call.args == 2 then
						list[#list + 1] = { file = file, from = statement.from, to = statement.to, annotation = node.from,
							count = #node.statements, target = statement.call.args[1],
							type_from = statement.call.args[2].from, type_to = statement.call.args[2].to,
							type_node = statement.call.args[2] }
					end
				end
				return
			end
			for _, field in ipairs(children[node.type]) do
				local value = node[field]
				if value and value.type then
					walk(value)
				else
					for _, item in ipairs(value or {}) do
						walk(item)
					end
				end
			end
		end
		local chunk = parse(source)
		if chunk then
			walk(chunk)
		end
	end
	table.sort(list, function(a, b)
		if a.file ~= b.file then
			return a.file < b.file
		end
		return a.from < b.from
	end)
	return list
end

function written.without(sources, list)
	local made, left = {}, {}
	for file, source in pairs(sources) do
		made[file] = source
	end
	local function blank(file, from, to)
		made[file] = made[file]:sub(1, from - 1) .. (" "):rep(to - from + 1) .. made[file]:sub(to + 1)
	end
	for _, one in ipairs(list) do
		local key = one.file .. " " .. one.annotation
		left[key] = (left[key] or one.count) - 1
		blank(one.file, one.from, one.to)
		if left[key] == 0 then
			blank(one.file, one.annotation, one.annotation + 2)
		end
	end
	return made
end

-- The same program with another type in place of a written one: text, or nothing if it can't be written.
function written.with(sources, one, text)
	local made = {}
	for file, source in pairs(sources) do
		made[file] = source
	end
	local source = made[one.file]
	made[one.file] = source:sub(1, one.type_from - 1) .. text .. source:sub(one.type_to + 1)
	return made
end

-- How a type is written in a file, or nothing if it can't be. sources: names are looked for there
function written.show(found, file, sources)
	local function show(one)
		if one.is_any or one.kind == "Parameter" or one.kind == "Unknown" or one.name == "nil" then
			return "Number"
		elseif one.kind == "Named" then
			for _, other in ipairs({ file, "m1", "m2" }) do
				if sources[other] and (sources[other]:find("%f[%w]" .. one.name .. " = {")) then
					return (other == file and "" or other .. ".") .. one.name
				end
			end
			return one.name
		end
		local function list(types)
			local texts = {}
			for index, item in ipairs(types) do
				texts[index] = show(item)
			end
			return table.concat(texts, ", ")
		end
		if one.kind == "Optional" then
			return "Optional(" .. show(one.of) .. ")"
		elseif one.kind == "Map" then
			return "Map(" .. show(one.key) .. ", " .. show(one.value) .. ")"
		elseif one.kind == "Function" then
			return "Function({ " .. list(one.params) .. " }, { " .. list(one.results) .. " })"
		elseif one.kind == "OneOf" then
			return "OneOf(" .. list(one.cases) .. ")"
		end
		return one.kind
	end
	return show(found)
end

return written
