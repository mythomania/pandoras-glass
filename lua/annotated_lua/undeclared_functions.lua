-- Finds the functions that other files can get although their parameters or results are only inferred from the body, so that a mistake there becomes their interface.
--
-- undeclared_functions(types) -> find(result, path, functions) -> declarations. Call it before closing.lua closes the file.
--   result: the type of what the file returns. functions: of scan.lua
--   declarations: { kind = "function", file, name, from, to, message }[], in the order of the source. from, to: the bytes of the name, or of the first line without one
--
-- walk.lua gives a function `undeclared` = { node, parameters, has_results, returns_nothing } unless its signature or its context declares all of it.
-- What a declared type replaces isn't reached: a value of a declared type leads to that type, not to what was assigned.
-- Of what is in results that aren't declared, only the methods and fields of classes count: once they are declared, anything else there is compared with that type. The same goes for
-- what a function hands to its parameters, such as a callback: it is an argument there.
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")
local messages = require("annotated_lua.messages")

return function(types)
	return function(result, path, functions)
		local declarations, reported = {}, {}

		local function report(undeclared, name)
			local node = undeclared.node
			if reported[node] then return end
			reported[node] = true
			local target = functions[node]
			local place = target and target.from and target or node
			if target then
				name = target.name or name
				if target.type == "Index" then
					local parts = {}
					while target.type == "Index" and target.key.type == "String" do
						table.insert(parts, 1, target.key.value)
						target = target.object
					end
					-- What is reached under the name of its class says more than `self`.
					if target.name and not (name and target.name == "self") then name = target.name .. "." .. table.concat(parts, ".") end
				end
			end
			declarations[#declarations + 1] = { kind = "function", file = path, name = name or "return", from = place.from, to = place.to,
				message = messages.undeclared_function(name, undeclared.parameters, not undeclared.has_results, undeclared.returns_nothing) }
		end

		-- seen[only_classes][is_read][type]
		local seen = { [true] = { [true] = {}, [false] = {} }, [false] = { [true] = {}, [false] = {} } }
		-- The parameters and results of functions, which are followed after everything that is reached by name, so that a function gets that name
		local waiting = {}
		local visit
		-- is_read: others get a value of this type; otherwise they hand one in. name: how the value is called, or nil
		visit = deep(function(type, is_read, only_classes, name)
			type = type.view_of or type
			if seen[only_classes][is_read][type] or seen[false][is_read][type] or type.closed or type.is_finished or type.is_library then
				return
			end
			seen[only_classes][is_read][type] = true
			local function visit_part(part, flips)
				visit(part, is_read ~= flips, only_classes, name)
			end
			local kind = type.kind
			if kind == "var" then
				for _, bound in ipairs(is_read and type.lower or type.upper) do visit(bound, is_read, only_classes, name) end
				for _, item in in_order(type.items or {}) do visit(item, is_read, only_classes, name) end
				for _, one in ipairs(is_read and type.packs or {}) do
					for index = 1, #one.pack do visit(one.pack[index], true, only_classes, name) end
					if one.pack.rest then visit(one.pack.rest, true, only_classes, name) end
				end
			elseif kind == "function" then
				local undeclared = type.undeclared
				if undeclared and is_read and not only_classes then report(undeclared, name) end
				waiting[#waiting + 1] = { pack = type.results, is_read = is_read, only_classes = only_classes or undeclared ~= nil and not undeclared.has_results }
				waiting[#waiting + 1] = { pack = type.params, is_read = not is_read, only_classes = true }
			elseif kind == "table" and type.bound then
				visit(type.bound, is_read, only_classes, name)
			elseif kind == "table" and not type.view_of and not type.viewed then
				local is_class = type.class ~= nil or type.instances ~= nil
				local function visit_entry(entry, only_classes, name)
					if entry.declared_as then
						visit(entry.declared_as, is_read, only_classes, name)
						return
					end
					local read = entry.get or entry.call
					if read then visit(read, is_read, only_classes, name) end
					if entry.value then visit(entry.value, is_read, only_classes, name) end
					if entry.set then visit(entry.set, not is_read, only_classes, name) end
				end
				local own_name = type.class_name or is_class and type.name or type.label or not type.declared and name or nil
				-- The fields of a type with parameters are made when they are first read, and those of its constructor say the same.
				for key, entry in in_order(rawget(type, "fields") or type.constructor and type.constructor.body.fields or {}) do
					local field_name = own_name and own_name .. "." .. tostring(key) or tostring(key)
					visit_entry(entry, only_classes and not is_class, field_name)
				end
				if type.args then types.each_part(type, visit_part) end
				if type.index then
					visit_entry(type.index.key, only_classes, name)
					visit_entry(type.index.value, only_classes, name)
				end
				if type.instances then visit(type.instances, is_read, only_classes, nil) end
				if type.class then visit(type.class, is_read, only_classes, nil) end
			elseif kind == "union" and type.name and rawget(type, "members") then
				for _, member in ipairs(type.members) do visit(member, is_read, only_classes, nil) end
			else
				types.each_part(type, visit_part)
			end
		end)
		visit(result, true, false, nil)
		local index = 1
		while waiting[index] do
			local one = waiting[index]
			types.each_part({ kind = "function", params = {}, results = one.pack }, function(part) visit(part, one.is_read, one.only_classes, nil) end)
			index = index + 1
		end
		table.sort(declarations, function(a, b) return a.from < b.from end)
		return declarations
	end
end
