-- Classes. plan.lua finds their parts.
--
-- classes(c) adds to c, the state of lower.lua: make_class(list, id, lead, at)
local names = require("annotated_lua.javascript.names")
local nodes = require("annotated_lua.javascript.nodes")
local shapes = require("annotated_lua.javascript.shapes")
local tree = require("annotated_lua.javascript.tree")
local UNDEFINED, field = nodes.UNDEFINED, nodes.field
local strip, each = tree.strip, tree.each

return function(c)
	local facts, plan, source = c.facts, c.plan, c.facts.source
	local locals = facts.locals
	local writer = c.writer

	-- Classes -------------------------------------------------------------------------------------------------------------------
	-- Fields that are somewhere set to what a call makes of them. TypeScript wants the type of those written down.
	local from_itself = {}
	each(facts.chunk.body, function(node)
		for index, target in ipairs(node.type == "Assign" and #node.targets == #node.values and node.targets or {}) do
			target = strip(target)
			local key = target.type == "Index" and strip(target.key).type == "String" and strip(target.key).value
			local has, reads = false, false
			each(node.values[index], function(one)
				has = has or one.type == "Call" or one.type == "MethodCall" or one.op == "%"
				reads = reads or key and one.type == "Index" and strip(one.key).value == key
			end)
			from_itself[key or false] = from_itself[key or false] or has and reads
		end
	end)

	local function constructor(class, instance, body)
		local maker = class.maker
		local literal = maker and maker.literal or strip(class.sites[1].args[1])
		local set_here = {}
		local function set_field(list, key, js, node, lead)
			local all = writer.text(instance.fields[key].get)
			set_here[key] = true
			local kinds = shapes.kinds(instance.fields[key].get)
			if kinds["nil"] and next(kinds, next(kinds)) == nil then
				c.refuse(node or class.id, "only_nil", key)
			end
			local docs
			if from_itself[key] or not node or c.is_literal(node) or c.found_text(node) ~= all then
				docs = {}
				c.long_line(docs, "@type {", all, "}")
			end
			list[#list + 1] = { k = "set", target = field({ k = "this" }, key), value = js, docs = docs, lead = lead, at = node and node.from }
		end
		-- Those that only a method sets.
		local function others(list)
			local keys = {}
			for key in pairs(instance.fields) do
				if not set_here[key] and not instance.class.fields[key] then
					keys[#keys + 1] = key
				end
			end
			table.sort(keys)
			for _, key in ipairs(keys) do
				set_field(list, key, UNDEFINED, nil, {})
			end
		end
		if maker then
			-- A local that is made only to become a field is that field.
			local in_literal = {}
			for _, item in ipairs(literal.items) do
				local id = item.key and c.id_of(item.value)
				if id then
					in_literal[id] = in_literal[id] and "twice" or strip(item.key).value
				end
			end
			local folded = {}
			for _, statement in ipairs(maker.func.body) do
				if statement == maker.at then
					break
				end
				for index, id in ipairs(statement.type == "Local" and statement.names or {}) do
					local key = in_literal[id]
					local info = locals[id]
					local one = statement.values[index]
					if key and key ~= "twice" and not info.captured and #statement.values == #statement.names and c.result_count(one) == 1
						and strip(one).type ~= "Function" and instance.fields[key] then
						local is_early = true
						for _, use in ipairs(plan.uses[id]) do
							is_early = is_early and use.to <= literal.to
						end
						folded[id] = is_early and key or nil
					end
				end
			end
			c.in_function(maker.func, 0, function(params)
				local docs, done = c.docs_for(maker.func, 0, maker.lead)
				for index = #(docs or {}), 1, -1 do
					if type(docs[index]) == "string" and docs[index]:find("^@returns") then
						table.remove(docs, index)
					end
				end
				-- The literal becomes the fields. Those that a local was made for are set where the local was.
				c.special[maker.at] = function(list)
					local last = literal.from
					for _, item in ipairs(literal.items) do
						local lead = c.comments.take(last, item.from)
						last = item.to
						if not folded[c.id_of(item.value)] then
							set_field(list, strip(item.key).value, c.value_in(list, item.value), item.value, lead)
							list[#list].trail = c.comments.take_trailing(item)
						end
					end
					others(list)
					if maker.variable then
						c.binding_of[maker.variable] = { is_this = true }
						c.self = maker.variable
					end
				end
				c.special[maker.final] = c.special[maker.final] or function() end
				for _, statement in ipairs(maker.func.body) do
					for _, id in ipairs(statement.type == "Local" and statement ~= maker.at and statement.names or {}) do
						if folded[id] then
							c.special[statement] = function(list, node)
								for index, one in ipairs(node.names) do
									if folded[one] then
										local js = c.value_in(list, node.values[index])
										c.binding_of[one] = { field = folded[one] }
										set_field(list, folded[one], js, node.values[index])
									else
										c.statement_of.Local(list, { type = "Local", names = { one }, values = { node.values[index] }, from = node.from,
											to = node.to })
									end
								end
							end
						end
					end
				end
				local outer = c.self
				local made = c.function_body(maker.func, 0, nil, true)
				c.self = outer
				done()
				body[#body + 1] = { k = "method", name = "constructor", params = params, body = made, docs = docs, lead = not docs and maker.lead or nil, trail = maker.node.trail,
					at = maker.node.from }
			end)
			return
		end
		-- From its fields.
		local outer = c.scope
		c.scope = names.scope(outer)
		local binding, texts, list = names.bind(c.scope, "fields"), {}, {}
		for index, item in ipairs(literal.items) do
			local key = item.key and strip(item.key).type == "String" and strip(item.key).value
			if not key then
				c.refuse(item, "class_literal")
			else
				local text = writer.text(instance.fields[key].get)
				texts[index] = names.field(key) .. ": " .. text
				set_field(list, key, field(c.name_of(binding), key), literal.items[index].value, {})
				list[#list].docs = nil
			end
		end
		others(list)
		c.scope = outer
		local docs = {}
		c.long_line(docs, "@param {", "{ " .. table.concat(texts, ", ") .. " }", "} fields")
		body[#body + 1] = { k = "method", name = "constructor", params = { binding }, body = list, docs = docs }
	end

	function c.make_class(list, id, lead, at)
		local class, instance = plan.classes[id], facts.class(id)
		local body = {}
		if #class.sites > 0 then
			constructor(class, instance, body)
		end
		for _, node in ipairs(class.methods) do
			local func, is_private = node.func, node.type == "LocalFunction"
			local name = is_private and node.name.name or node.target.key.value
			local has_self = is_private or node.method
			local function make()
				local skip = is_private and 1 or 0
				return c.in_function(func, skip, function(params)
					local own = is_private and node.name or { key = name, self = node.method and node or nil }
					local docs, done = c.docs_for(func, skip, node.lead, node.stated or is_private and facts.stated(node.name),
						c.needs_results(func, is_private and node.name or name), node.method)
					local made = c.function_body(func, skip, own)
					done()
					body[#body + 1] = { k = "method", name = names.field(name), params = params, body = made, docs = docs, private = is_private,
						is_static = not has_self, lead = not docs and node.lead or nil, trail = node.trail, at = node.from, gap = #body > 0 }
				end)
			end
			if has_self then
				c.with_self(is_private and func.params[1] or node, make)
			else
				make()
			end
		end
		list[#list + 1] = { k = "class", binding = c.binding_of[id], body = body, export = class.exported, lead = lead, gap = true, at = at }
	end
end
