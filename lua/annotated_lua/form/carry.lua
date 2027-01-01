-- Hands something down to where a change needs it: each function on the way gets it from those that call it, up to where it's in reach. docs/changing_code.md says how a change states it.
--
-- carry(meaning, world) -> M
-- M.read(handed, how) -> things, by name. handed: as the change has it. how: { add(message, where), modules = { [name] = symbol }, facts, where }
--   thing = { name, names, type, wanted() -> the type as a condition has it, type_parts, is_named_type, is_name = { [name] = true }, available, as?, field_of_parts? }
--     names: those that it can have, the first that is free counts. available: { text, hole?, where(bound), parts(name) -> parts }[]: where it's in reach besides what its type says
--   parts: what becomes a text in a file: each a text, { module = name }, { type = thing }, { need = key } or { same_field = thing }
-- M.run(things, seeds, hooks) -> result. seeds: { key, path, from, to, needs = { name, at }[], gone }[]: the places of steps that write these things. gone: { ["path:Type.field"] = true }: the
--   fields that they do away with. key: begins with the path and ":"
--   hooks: files: the paths of all Lua files. other_files: those of the other texts. files_knowing(path): those that can have something of this one. in_checking_order(paths): the order in which `look` is cheapest. look(path, ask) -> ask(file), for a file that meaning has opened. requires_of(path) -> path[]
--     places(path) -> { key, from, to, names = { [name] = true }, keeps(at), is_in_hole(at) }[]: what steps do in a file. keeps: whether what stands at this byte is still there afterwards
--     write(path, edits, text_of) -> { key, reason }[]: writes them together with the places of steps, and says which edits and places can't be. The last call for a file counts
--       text_of(key of a seed, name, at) -> parts, or nil if the place has to stay as it is
--   result = { edits = { [path] = edit[] }, causes = { path, from, to, reason, count }[], waiting = { [key of a seed] = true }, perhaps = { path, from, to, reason }[], takers = { info, thing, path, name }[], calls,
--       goes, kept: of unneeded.lua }
--     edit = { key, kind, from, to, build(context) -> edits of rewrite.lua }. context: as there, with text(parts) -> text. causes: what is in the way, with the number of places that wait for it.
--     Nothing is written that leads to one
local conditions = require("annotated_lua.form.conditions")
local new_handing = require("annotated_lua.form.handing")
local list_edits = require("annotated_lua.form.list_edits")
local patterns = require("annotated_lua.form.patterns")
local find_unneeded = require("annotated_lua.form.unneeded")
local in_order = require("annotated_lua.in_order")

local FIELDS = { type = "string", available = "table", as = "string", field_of = "string", other_names = "table" }
local SOURCE_FIELDS = { write = "string", where = "string" }

return function(meaning, world)
	local M = {}
	local handing = new_handing(meaning, world)

	-- The text of a pattern as parts, and its only hole
	local function read_parts(text, modules)
		local pattern, problem = patterns.read(text)
		if not pattern then return nil, problem.message end
		if #pattern.names > 1 then return nil, "it can only have one hole" end
		local marks = {}
		for _, hole in ipairs(pattern.holes) do marks[#marks + 1] = { from = hole.from, to = hole.to, is_hole = true } end
		patterns.walk(pattern.node, function(node)
			if node.type == "Name" and modules[node.name] then marks[#marks + 1] = { from = node.from, to = node.to, module = node.name } end
		end)
		table.sort(marks, function(one, other) return one.from < other.from end)
		local function parts(name)
			local list, after = {}, 1
			for _, mark in ipairs(marks) do
				list[#list + 1] = text:sub(after, mark.from - 1)
				list[#list + 1] = mark.is_hole and name or { module = mark.module }
				after = mark.to + 1
			end
			list[#list + 1] = text:sub(after)
			return list
		end
		return pattern, parts
	end

	function M.read(handed, how)
		local things = {}
		local function read_type(text, name, what)
			local pattern, parts = read_parts(text, how.modules)
			if not pattern then return how.add(("the %s of '%s' can't be read: %s"):format(what, name, parts), how.where) end
			local told, problems = conditions.read(text, pattern, how.facts, world.outside, how.where)
			if not told then return how.add(("the %s of '%s': %s"):format(what, name, problems[1].message), how.where) end
			return told, parts()
		end
		for name, one in in_order(handed) do
			local thing = { name = name, names = { name }, is_name = { [name] = true }, available = {} }
			if type(name) ~= "string" or not name:find("^[%a_][%w_]*$") then return how.add("what is handed needs a name that a parameter can have", how.where) end
			if type(one) ~= "table" or not one.type then return how.add("'" .. name .. "' needs a 'type'", how.where) end
			for field, value in pairs(one) do
				if not FIELDS[field] then how.add("what is handed has no '" .. tostring(field) .. "'", how.where)
				elseif type(value) ~= FIELDS[field] then how.add(("'%s' of '%s' is a %s"):format(field, name, FIELDS[field]), how.where) return nil end
			end
			if how.modules[name] then how.add("'" .. name .. "' is a module as well: one of them needs another name here", how.where) end
			if one.as and one.as ~= "parameter" and one.as ~= "field" then how.add("'as' is \"parameter\" or \"field\"", how.where) end
			for _, other in ipairs(one.other_names or {}) do thing.names[#thing.names + 1], thing.is_name[other] = other, true end
			local told, parts = read_type(one.type, name, "type")
			if told then
				thing.type, thing.type_parts, thing.as = one.type, parts, one.as
				thing.wanted = function() return told({}) end
				thing.is_named_type = meaning.is_symbol(thing.wanted())
			end
			if one.field_of then thing.field_of_parts = select(2, read_type(one.field_of, name, "'field_of'")) end
			for _, source in ipairs(one.available or {}) do
				for field, value in pairs(type(source) == "table" and source or {}) do
					if type(value) ~= SOURCE_FIELDS[field] then how.add("'available' is a list of { write, where }", how.where) return nil end
				end
				if type(source) ~= "table" or not source.write then how.add("'available' is a list of { write, where }", how.where) return nil end
				local pattern, source_parts = read_parts(source.write, how.modules)
				if not pattern then how.add("'" .. source.write .. "': " .. source_parts, how.where)
				elseif pattern.names[1] and not source.where then how.add("'" .. source.write .. "' needs a 'where' that says which " .. pattern.names[1], how.where)
				else
					local where, problems = function() return true end, nil
					if source.where then where, problems = conditions.read(source.where, pattern, how.facts, world.outside, how.where .. ", where") end
					if where then thing.available[#thing.available + 1] = { text = "'" .. source.write .. "'", hole = pattern.names[1], where = where, parts = source_parts }
					else how.add(problems[1].message .. ": " .. source.where, how.where) end
				end
			end
			things[name] = thing
		end
		return things
	end

	function M.run(things, seeds, hooks)
		local gone = {}
		for _, seed in ipairs(seeds) do
			for name in pairs(seed.gone) do gone[name] = true end
		end
		-- What is found out once holds for all further tries: answers[question]
		local answers = {}
		local function ask(path, question, find)
			local key = path .. "\0" .. question
			if answers[key] == nil then answers[key] = hooks.look(path, find) or false end
			return answers[key] or nil
		end
		-- as_parameter[function]: its record doesn't fit. name_index[function]: how many names were no good. refused[key]: why an edit or a place can't be written
		local as_parameter, name_index, refused = {}, {}, {}
		local RESTART = {}
		-- Every file that a try has written, so that a later one writes it again
		local is_written = {}
		for _, seed in ipairs(seeds) do is_written[seed.path] = true end
		local function cause(path, from, to, reason) return { path = path, from = from, to = to, reason = reason } end

		local requirers
		local function requirers_of(path)
			if not requirers then
				requirers = {}
				for _, other in ipairs(hooks.files) do
					local has = {}
					for _, one in ipairs(hooks.requires_of(other)) do
						if not has[one] then
							has[one], requirers[one] = true, requirers[one] or {}
							table.insert(requirers[one], other)
						end
					end
				end
			end
			return requirers[path] or {}
		end
		local function uses_in(path, reach)
			return ask(path, "uses " .. (reach.id or table.concat({ reach.path, unpack(reach.names) }, " ")), function(file) return handing.uses(file, reach) end)
		end
		-- The files that can name this
		local function files_for(reach)
			local list, has = { reach.path }, { [reach.path] = true }
			local function add(path)
				if not has[path] then has[path], list[#list + 1] = true, path end
			end
			for _, path in ipairs(requirers_of(reach.path)) do add(path) end
			if #reach.names == 0 then return list end
			local is_handed_on = #reach.names > 1
			for index = 1, is_handed_on and 0 or #list do
				for _, use in ipairs(uses_in(list[index], { path = reach.path, names = {} })) do
					is_handed_on = is_handed_on or not (use.kind == "reach" and use.reach.path == reach.path and #use.reach.names == 0)
				end
			end
			-- Where the whole module, or an object of a class, can have come to
			if is_handed_on then
				for _, path in ipairs(hooks.files_knowing(reach.path)) do add(path) end
			end
			local own, name = {}, reach.names[#reach.names]
			for _, path in ipairs(list) do
				if world.read(path):find(name, 1, true) then own[#own + 1] = path end
			end
			return hooks.in_checking_order(own)
		end
		-- Where a text has the name or the path of a module, as what starts it may. A name without a dot can be any word, so it isn't looked for.
		local naming
		local function named_in_texts(path)
			if not naming then
				local module_of = {}
				naming = {}
				for _, one in ipairs(hooks.files) do
					module_of[one], module_of[(one:gsub("^lua/", ""):gsub("%.lua$", ""):gsub("/init$", ""):gsub("/", "."))], naming[one] = one, one, {}
				end
				local function scan(other, is_lua)
					local source = world.read(other)
					for from, name, to in source:gmatch("()([%w_/%-]+[./][%w_./%-]*[%w_])()") do
						local own = module_of[name] or module_of[name:match("/(lua/.*)$")]
						if own and is_lua and not source:sub(math.max(from - 10, 1), from - 1):find("%f[%w_.]require%(?[\"']$") then naming[own][other] = true
						elseif own and not is_lua and source:sub(from - 1, from - 1):find("[\"'=]") then table.insert(naming[own], { path = other, from = from, to = to - 1 }) end
					end
				end
				for _, one in ipairs(hooks.files) do scan(one, true) end
				-- Prose and lists only speak of modules.
				for _, one in ipairs(hooks.other_files) do
					if not one:find("%.md$") and not one:find("%.txt$") then scan(one, false) end
				end
			end
			local list = { unpack(naming[path]) }
			for other in in_order(naming[path]) do
				if type(other) == "string" then
					for _, one in ipairs(ask(other, "texts " .. path, function(file) return handing.texts_with(file, { path, (path:gsub("^lua/", ""):gsub("%.lua$", ""):gsub("/init$", ""):gsub("/", ".")) }) end) or {}) do
						list[#list + 1] = { path = other, from = one.from, to = one.to }
					end
				end
			end
			return list
		end
		-- Calls found(path, use) for each use, under all names that it gets
		local function each_use(path, reach, found)
			local waiting, seen = { { path = path, reach = reach } }, {}
			while waiting[1] do
				local one = table.remove(waiting, 1)
				local key = one.reach.id and one.path .. ":" .. one.reach.id or one.reach.path .. " " .. table.concat(one.reach.names, ".")
				if not seen[key] then
					seen[key] = true
					for _, where in ipairs(one.reach.id and { one.path } or files_for(one.reach)) do
						for _, use in ipairs(uses_in(where, one.reach)) do
							if use.kind == "reach" then waiting[#waiting + 1] = { path = where, reach = use.reach } else found(where, use) end
						end
					end
				end
			end
		end
		-- Whether a step decides what becomes of this use
		local function is_of_step(path, use, thing)
			for _, place in ipairs(hooks.places(path)) do
				if not refused[place.key] and place.from <= use.from and use.to <= place.to and (not place.keeps(use.to) or place.names[thing.name] and not place.is_in_hole(use.from)) then return true end
			end
			return false
		end

		local function try()
			local needs, takers, order = {}, {}, {}
			local perhaps, seen_perhaps = {}, {}
			local function need(path, at, thing)
				local key = path .. ":" .. at .. ":" .. thing.name
				if not needs[key] then
					needs[key] = { key = key, path = path, at = at, thing = thing }
					order[#order + 1] = needs[key]
				end
				return key
			end
			-- record: if it's to be a field of this type, for all functions that take one
			local function taker_of(path, from, thing, record)
				local key = record and path .. ":" .. record.type_from .. "." .. thing.name or path .. ":" .. from .. ":" .. thing.name
				if record and as_parameter[key] then return taker_of(path, from, thing) end
				if not takers[key] then
					takers[key] = { key = key, path = path, from = from, thing = thing, needs = {}, lists = {}, calls = 0, is_field = record ~= nil }
					order[#order + 1] = takers[key]
				end
				return takers[key]
			end

			local function resolve(one)
				local found = ask(one.path, "reach " .. one.at .. " " .. one.thing.name, function(file) return handing.in_reach(file, one.at, one.thing, gone) end)
				one.text = found.text
				if found.reason then one.cause = cause(one.path, one.at, one.at, found.reason) end
				if not found.taker then return end
				local info = ask(one.path, "function " .. found.taker, function(file) return handing.function_at(file, found.taker) end)
				local taker = taker_of(one.path, found.taker, one.thing, one.thing.as ~= "parameter" and not info.reason and not info.reach.reason and info.record or nil)
				one.taker, one.record = taker, info.record
				taker.asked_at = taker.asked_at or {}
				table.insert(taker.asked_at, one)
			end

			-- is_field: whether it becomes a field of the record that the function takes
			local function call_sites(taker)
				local info, thing = taker.info, taker.thing
				local function give_up()
					as_parameter[taker.key] = true
					error(RESTART, 0)
				end
				local function add(path, at, list, kind, name)
					taker.calls = taker.calls + 1
					local key = need(path, at, thing)
					taker.needs[#taker.needs + 1] = key
					taker.lists[#taker.lists + 1] = { path = path, at = at, list = list, kind = kind, need = key, name = name }
				end
				local seen = {}
				local function follow(path, reach, name, index, is_method)
					local has_use = false
					each_use(path, reach, function(where, use)
						local key = where .. ":" .. use.from
						has_use = has_use or use.kind ~= "perhaps"
						if seen[key] or is_of_step(where, use, thing) then return end
						seen[key] = true
						if use.kind == "perhaps" then
							if not seen_perhaps[key] then seen_perhaps[key], perhaps[#perhaps + 1] = true, cause(where, use.from, use.to, ("perhaps '%s', which takes '%s' now: %s"):format(name, thing.name, use.reason)) end
						elseif use.kind == "value" then
							if taker.is_field then give_up() end
							taker.causes[#taker.causes + 1] = cause(where, use.from, use.to, ("'%s' needs '%s', but %s"):format(name, thing.name, use.reason))
						elseif not taker.is_field then
							local list = use.call.args
							-- After what stands for `self`
							local has_self = is_method and not use.call.is_method
							if has_self or not is_method and use.call.is_method then
								taker.causes[#taker.causes + 1] = cause(where, use.from, use.to, ("'%s' is a method in one place and called like a function in another"):format(name))
							else
								add(where, use.call.at, list, "args")
							end
						else
							local argument = use.call.arguments[index + (is_method and not use.call.is_method and 1 or not is_method and use.call.is_method and -1 or 0)]
							if argument and argument.literal then
								local has = false
								for _, own in ipairs(argument.literal.names) do has = has or own == taker.name end
								if not has and not seen[where .. ":" .. argument.literal.at] then
									seen[where .. ":" .. argument.literal.at] = true
									add(where, argument.literal.at, argument.literal.items, "literal", taker.name)
								end
							elseif not (argument and argument.param and where == taker.path and (argument.param.id == info.record.param_from or info.record.others[argument.param.id])) then give_up() end
						end
					end)
					return has_use
				end
				local has_use = follow(taker.path, info.reach, info.name, taker.is_field and info.record.index, info.is_method)
				for _, one in in_order(taker.is_field and info.record.others or {}) do
					local other = ask(taker.path, "function " .. one.func_from, function(file) return handing.function_at(file, one.func_from) end)
					if not has_use or other.reason or other.reach.reason or not follow(taker.path, other.reach, other.name, one.index, other.is_method) then give_up() end
				end
				for _, one in ipairs(info.reach.path and named_in_texts(info.reach.path) or {}) do
					local key = one.path .. ":" .. one.from .. ":" .. info.name
					if not seen_perhaps[key] then seen_perhaps[key], perhaps[#perhaps + 1] = true, cause(one.path, one.from, one.to, ("perhaps '%s', which takes '%s' now: a text names its module"):format(info.name, thing.name)) end
				end
				if not has_use and not taker.causes[1] then taker.causes[1] = cause(taker.path, taker.from, taker.from, ("nobody is found who calls '%s', which needs '%s'"):format(info.name, thing.name)) end
			end
			local function hand(taker)
				taker.causes = {}
				local thing, path = taker.thing, taker.path
				local info = ask(path, "function " .. taker.from, function(file) return handing.function_at(file, taker.from) end)
				taker.info = info
				if refused[taker.key] then taker.causes[1] = cause(path, taker.from, taker.from, refused[taker.key]) return end
				if info.reason or info.reach.reason then
					taker.causes[1] = cause(path, taker.from, taker.from, info.reason or ("'%s' needs '%s', but %s"):format(info.name, thing.name, info.reach.reason))
					return
				end
				if thing.as == "field" and not taker.is_field then
					taker.causes[1] = cause(path, taker.from, taker.from, ("'%s' takes no record that only it has, so '%s' can't be a field"):format(info.name, thing.name))
					return
				end
				-- Checked again once all places are known that need it there
				taker.name = thing.names[(name_index[taker.key] or 0) + 1]
				call_sites(taker)
			end

			for _, seed in ipairs(seeds) do
				for _, one in ipairs(refused[seed.key] and {} or seed.needs) do need(seed.path, one.at, things[one.name]) end
			end
			local index = 1
			while order[index] do
				if order[index].at then resolve(order[index]) else hand(order[index]) end
				index = index + 1
			end

			-- A name has to be free wherever it's used.
			for _, taker in ipairs(order) do
				if taker.needs and not taker.causes[1] then
					local taken
					if taker.is_field then
						if taker.info.record.field_names[taker.name] then taken = taker.info.record.type_from end
						for _, one in ipairs(taker.asked_at) do
							local is_seen = ask(taker.path, "sees " .. one.at .. " " .. one.record.param_from, function(file) return handing.sees(file, one.at, one.record.param, one.record.param_from) end)
							if not is_seen then
								as_parameter[taker.key] = true
								error(RESTART, 0)
							end
						end
					else
						for _, one in ipairs({ {}, unpack(taker.asked_at) }) do
							taken = taken or ask(taker.path, "taken " .. taker.from .. " " .. tostring(one.at) .. " " .. taker.name, function(file) return handing.is_taken(file, taker.from, one.at, taker.name) end)
						end
					end
					if taken then
						name_index[taker.key] = (name_index[taker.key] or 0) + 1
						if taker.thing.names[name_index[taker.key] + 1] then error(RESTART, 0) end
						name_index[taker.key] = name_index[taker.key] - 1
						taker.causes[1] = cause(taker.path, taken, taken, ("'%s' needs '%s', but the name is taken there: 'other_names' can have another one"):format(taker.info.name, taker.name))
					end
				end
			end
			return { needs = needs, takers = takers, perhaps = perhaps }
		end

		local function tried()
			while true do
				local good, found = pcall(try)
				if good then return found end
				if found ~= RESTART then error(found, 0) end
			end
		end

		local function text_of_need(one)
			if one.text then return one.text end
			return { one.taker.is_field and one.record.param .. "." .. one.taker.name or one.taker.name }
		end

		-- All edits for these takers and for what goes, by file. What several things change in one list is one edit.
		local function edits_of(takers, goes)
			local by_path, by_key = {}, {}
			-- owner: the key of a taker, or of something that goes
			local function edit_at(path, kind, at, owner, from, to)
				local key = path .. ":" .. kind .. ":" .. at
				local one = by_key[key]
				if not one then
					one = { key = key, kind = kind, from = from, to = to, adds = {}, goes = {}, owners = {} }
					by_key[key], by_path[path] = one, by_path[path] or {}
					table.insert(by_path[path], one)
				end
				one.owners[owner] = true
				return one
			end
			local function edit_list(path, kind, at, owner, list)
				local last = list.items[#list.items]
				return edit_at(path, kind, at, owner, list.open, last and last.to or list.open - 1)
			end
			-- What is added, as a text. Things come in the order of their names.
			local function text_of(one, context, separator)
				table.sort(one.adds, function(first, second) return first.name < second.name end)
				local texts = {}
				for index, add in ipairs(one.adds) do texts[index] = (add.before or "") .. context.text(add.parts) .. (add.after or "") end
				return table.concat(texts, separator)
			end
			local function edit_params(path, info, owner)
				local params = edit_list(path, "params", info.from, owner, info.params)
				function params.build(context)
					local text = text_of(params, context, list_edits.separator(context.source, info.params))
					return list_edits.change_list(context.source, info.params, text ~= "" and info.has_rest and not info.params.items[1] and text .. ", " or text, params.goes)
				end
				for _, comment in ipairs(ask(path, "comments " .. info.from, function(file) return handing.comments(file, info) end) or {}) do
					local named = table.concat(info.param_names, ", ")
					local said = edit_at(path, "comment", comment, owner, comment, comment + #named - 1)
					function said.build(context)
						local names = {}
						if params.adds[1] then names[1] = text_of(params, context, ", ") end
						for index, name in ipairs(info.param_names) do
							if not params.goes[index] then names[#names + 1] = name end
						end
						local text = table.concat(names, ", ")
						if info.has_rest and (text == "") ~= (named == "") then text = named == "" and text .. ", " or text end
						return { { from = comment, to = comment + #named - 1, parts = { text } } }
					end
				end
				return params
			end
			local function edit_signature(path, info, owner)
				local signature = edit_at(path, "signature", info.from, owner, list_edits.line_start(world.read(path), info.signature and info.signature.from or info.header_to + 1), info.to)
				function signature.build(context) return list_edits.change_signature(context.source, info, text_of(signature, context, "; "), signature.goes) end
				return signature
			end
			local function edit_table(path, kind, at, owner, list)
				local own = edit_list(path, kind, at, owner, list)
				function own.build(context) return list_edits.change_table(context.source, list, text_of(own, context, list_edits.separator(context.source, list)), own.goes) end
				return own
			end
			local function edit_args(path, at, owner, list)
				local own = edit_list(path, "args", at, owner, list)
				function own.build(context) return list_edits.change_list(context.source, list, text_of(own, context, list_edits.separator(context.source, list)), own.goes) end
				return own
			end
			local function add(edit, thing, before, parts, after) edit.adds[#edit.adds + 1] = { name = thing.name, before = before, parts = parts, after = after } end
			for _, taker in ipairs(takers) do
				local info, thing, path, owner = taker.info, taker.thing, taker.path, taker.key
				if taker.is_field then
					local record = info.record
					add(edit_table(path, "fields", record.type_from, owner, record.fields), thing, taker.name .. " = ", thing.type_parts)
					if thing.field_of_parts then
						local extends = edit_at(path, "extends", record.type_from .. thing.name, owner, record.type_to + 1, record.type_to)
						function extends.build(context)
							local is_last = context.source:find("^[ \t]*\n", record.type_to + 1)
							return { { from = record.type_to + 1, to = record.type_to, parts = { (is_last and "\n" .. context.source:match("^[ \t]*", list_edits.line_start(context.source, record.type_to)) .. "--: " or "; ")
								.. "extends(" .. record.type_name .. ", " .. context.text(thing.field_of_parts) .. ")" } } }
						end
					end
				else
					add(edit_params(path, info, owner), thing, nil, { taker.name })
					if info.is_typed then add(edit_signature(path, info, owner), thing, "is(" .. taker.name .. ", ", thing.type_parts, ")") end
				end
				for _, one in ipairs(taker.lists) do
					local own = one.kind == "literal" and edit_table(one.path, "literal", one.at, owner, one.list) or edit_args(one.path, one.at, owner, one.list)
					add(own, thing, one.name and one.name .. " = ", one.need_text)
					own.is_call = true
				end
			end
			for _, one in ipairs(goes) do
				for _, edit in ipairs(one.edits) do
					local own
					if edit.kind == "params" then own = edit_params(edit.path, edit.info, one.key)
					elseif edit.kind == "signature" then own = edit_signature(edit.path, edit.info, one.key)
					elseif edit.kind == "args" then own = edit_args(edit.path, edit.at, one.key, edit.list)
					elseif edit.kind == "local" then
						own = edit_at(edit.path, "local", edit.at, one.key, edit.statement.from, edit.statement.to)
						function own.build(context) return list_edits.change_local(context.source, edit.statement, own.goes) end
					else own = edit_table(edit.path, edit.kind, edit.at, one.key, edit.list) end
					own.goes[edit.index] = true
				end
			end
			return by_path
		end

		-- What nothing needs any more once the steps and these takers are written
		local function unneeded(needed, takers)
			local starts, used = {}, {}
			for path in in_order(is_written) do
				for _, place in ipairs(hooks.places(path)) do
					if not refused[place.key] then starts[#starts + 1] = { path = path, from = place.from, to = place.to, is_gone = function(at) return not place.keeps(at) end } end
				end
			end
			for _, one in ipairs(needed) do
				local texts = {}
				for _, part in ipairs(text_of_need(one)) do texts[#texts + 1] = type(part) == "string" and part or "." end
				local name, field = table.concat(texts):match("^([%a_][%w_]*)%.?([%w_]*)")
				local id = name and (ask(one.path, "local " .. one.at .. " " .. name, function(file) return { handing.local_at(file, one.at, name) } end) or {})[1]
				if id then used[one.path .. ":" .. id], used[one.path .. ":" .. id .. "." .. field] = true, true end
			end
			return find_unneeded(starts, { ask = ask, each_use = each_use, named_in_texts = named_in_texts, handing = handing, read = world.read,
				is_used = function(path, id, field) return used[path .. ":" .. id .. (field and "." .. field or "")] end, can_go = function(key) return not refused[key] end,
				has_place = function(path, from, to)
					for _, place in ipairs(hooks.places(path)) do
						if not refused[place.key] and place.from <= to and from <= place.to and not (place.from <= from and to <= place.to and place.is_in_hole(from)) then return true end
					end
					return false
				end })
		end

		local waiting, causes, cause_of = {}, {}, {}
		local function wait(seed, one)
			waiting[seed.key] = one
			refused[seed.key] = refused[seed.key] or one.reason
			local key = one.path .. ":" .. one.from .. ":" .. one.reason
			if not cause_of[key] then
				cause_of[key], causes[#causes + 1] = one, one
				one.seeds, one.count = {}, 0
			end
			if not cause_of[key].seeds[seed.key] then cause_of[key].seeds[seed.key], cause_of[key].count = true, cause_of[key].count + 1 end
		end
		while true do
			local found = tried()
			local is_bad, is_changed = {}, true
			while is_changed do
				is_changed = false
				for _, one in pairs(found.needs) do
					if not is_bad[one] and (one.cause or one.taker and is_bad[one.taker]) then is_bad[one], is_changed = true, true end
				end
				for _, one in pairs(found.takers) do
					local bad = one.causes[1] ~= nil
					for _, key in ipairs(one.needs) do bad = bad or is_bad[found.needs[key]] end
					if bad and not is_bad[one] then is_bad[one], is_changed = true, true end
				end
			end
			-- Calls visit for all that a need leads to.
			local function each_below(start, visit)
				local seen, left = {}, { start }
				while left[1] do
					local one = table.remove(left)
					if not seen[one] then
						seen[one] = true
						visit(one)
						left[#left + 1] = one.taker
						for _, key in ipairs(one.needs or {}) do left[#left + 1] = found.needs[key] end
					end
				end
			end
			local has_new_waiting = false
			local takers, has_taker, needed = {}, {}, {}
			for _, seed in ipairs(seeds) do
				for _, one in ipairs(refused[seed.key] and {} or seed.needs) do
					local start = found.needs[seed.path .. ":" .. one.at .. ":" .. one.name]
					if is_bad[start] then
						has_new_waiting = true
						each_below(start, function(one)
							if one.cause then wait(seed, one.cause) end
							for _, own in ipairs(one.causes or {}) do wait(seed, own) end
						end)
					end
				end
			end
			if not has_new_waiting then
				for _, seed in ipairs(seeds) do
					for _, own in ipairs(refused[seed.key] and {} or seed.needs) do
						each_below(found.needs[seed.path .. ":" .. own.at .. ":" .. own.name], function(one)
							if has_taker[one] then return end
							has_taker[one] = true
							table.insert(one.needs and takers or needed, one)
						end)
					end
				end
				for _, taker in ipairs(takers) do
					for _, one in ipairs(taker.lists) do one.need_text = text_of_need(found.needs[one.need]) end
				end
				local goes, kept = unneeded(needed, takers)
				local edits, has_refused, calls = edits_of(takers, goes), false, 0
				local function text_of(key, name, at)
					return not refused[key] and text_of_need(found.needs[key:match("^(.-):") .. ":" .. at .. ":" .. name]) or nil
				end
				-- What an earlier try has written is written again without it.
				for path in pairs(edits) do is_written[path] = true end
				for path in in_order(is_written) do
					for _, edit in ipairs(edits[path] or {}) do calls = calls + (edit.is_call and 1 or 0) end
					for _, one in ipairs(hooks.write(path, edits[path] or {}, text_of)) do
						local own
						for _, edit in ipairs(edits[path] or {}) do own = edit.key == one.key and edit or own end
						-- What only goes can also stay, so that is tried first.
						local owners, has_going = {}, false
						for _, each in ipairs(goes) do
							if own and own.owners[each.key] then owners[#owners + 1], has_going = each.key, true end
						end
						for key in in_order(not has_going and (own and own.owners or { [one.key] = true }) or {}) do owners[#owners + 1] = key end
						for _, key in ipairs(owners) do
							has_refused = has_refused or not refused[key]
							for _, seed in ipairs(seeds) do
								if seed.key == key and not refused[key] then wait(seed, cause(seed.path, seed.from, seed.to, one.reason)) end
							end
							refused[key] = refused[key] or own and ("it can't be written in %s: %s"):format(path, one.reason) or one.reason
						end
					end
				end
				if not has_refused then return { edits = edits, causes = causes, waiting = waiting, perhaps = found.perhaps, takers = takers, calls = calls, goes = goes, kept = kept } end
			end
		end
	end

	return M
end
