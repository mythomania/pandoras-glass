-- What a function takes, as something to fill in, made of its type alone (web.described).
--
--   form.new(options) -> Form; options:
--     kind: what is asked for; label: what it's called if it's a single value
--     types, known(wanted) -> List(Known): the things a person can choose from where a thing is asked for: those that fit the type `wanted`
--     kept: ui.kept's, for this form alone; answers: what isn't typed: which checks are on, what was chosen, how many there are of something. Both are all of its state, so whoever keeps
--       them has a half-filled form again after a new start. Texts of passwords aren't kept
--     changed(): something else is to be shown. send(): Enter in a text of one line. leave(): Escape in any text
--   Form: things() -> what to show; value() -> what was filled in, or nil and why not yet; ask(): the first text wants the keys
local described = require("web.described")
local keeping = require("ui.kept")
local controls = require("ui.control")
local json = require("web.json")
local look = require("everything.look").sheet
local things = require("ui.things")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: local Kind = described.Kind
--: Known = { at = String, text = String, type = String }
--: Options = { kind = Kind, label = String, types = described.Types, known = Function({ String }, { List(Known) }), kept = keeping.Kept, answers = Map(String, String), now_ms = Function({}, { Number }), changed = Function({}, {}), send = Function({}, {}), leave = Function({}, {}) }
--: Form = { things = Function({}, { List(things.Thing) }), value = Function({}, { Optional(Json), Optional(String) }), ask = Function({}, {}) }
--: Pick = { key = String, text = String }

local NULL = { is = "null" } --: is(NULL, Json)

-- The records of a type with functions are things, which are chosen and not made.
local function is_thing(types, name)
	--: is(types, described.Types)
	--: is(name, String)
	local own = types[name]
	if not own then return false end
	if own.is == "record" then return #own.functions > 0
	elseif own.is == "cases" then
		for _, one in ipairs(own.of) do if is_thing(types, one) then return true end end
		return false
	else return false end
end
--: is_function(is_thing, { described.Types, String }, { Boolean })
M.is_thing = is_thing

function M.new(o)
	--: is(o, Options)
	local picks = {} --: is(picks, Map(String, List(Pick)))
	local sources = {} --: is(sources, Map(String, controls.Source))
	local answers, types = o.answers, o.types

	-- The same source for each place, as a list that is open stays open then.
	local function source_of(path, now)
		--: is(path, String)
		--: is(now, List(Pick))
		picks[path] = now
		local source = sources[path]
		if source then return source end
		local function all() return picks[path] or {} end
		--: is_function(all, {}, { List(Pick) })
		local new = { count = function() return #all() end, key_at = function(i)
			local one = all()[i]
			return one and one.key
		end, index_of = function(key)
			for i, one in ipairs(all()) do if one.key == key then return i, true end end
			return 1, false
		end, name = function(key)
			for _, one in ipairs(all()) do if one.key == key then return one.text end end
			return ""
		end } --: is(new, controls.Source)
		sources[path] = new
		return new
	end
	--: is_function(source_of, { String, List(Pick) }, { controls.Source })
	local function answer(path, value)
		--: is(path, String)
		--: is(value, Optional(String))
		answers[path] = value
		o.changed()
	end
	--: is_function(answer, { String, Optional(String) }, {})
	local function field_of(path, holds)
		--: is(path, String)
		--: is(holds, String)
		return o.kept:field(path, { now_ms = o.now_ms, password = holds == "a password", multiline = holds == "content" })
	end
	local function rows_of(path)
		--: is(path, String)
		local rows = {} --: is(rows, List(String))
		for one in (answers[path] or ""):gmatch("%d+") do rows[#rows + 1] = one end
		return rows
	end
	--: is_function(rows_of, { String }, { List(String) })
	local function known_of(wanted)
		--: is(wanted, String)
		local all = {} --: is(all, List(Pick))
		for i, one in ipairs(o.known(wanted)) do all[i] = { key = one.at, text = one.text } end
		return all
	end
	--: is_function(known_of, { String }, { List(Pick) })

	local add
	local function labeled(out, path, label, thing)
		--: is(out, List(things.Thing))
		--: is(path, String)
		--: is(label, String)
		--: is(thing, things.Thing)
		out[#out + 1] = { kind = "group", key = path, look = look.asked, children = { { kind = "text", key = "label", look = look.label, text = label }, thing } }
	end
	-- What to show for a type, in `out`.
	function add(out, kind, path, label)
		--: is(out, List(things.Thing))
		--: is(kind, Kind)
		--: is(path, String)
		--: is(label, String)
		if kind.is == "text" then
			labeled(out, path, label, { kind = "field", key = "text", look = kind.holds == "content" and look.long or look.short, label = label, field = field_of(path, kind.holds),
				done = function(how) if how == "enter" then o.send() elseif how == "escape" then o.leave() end end })
		elseif kind.is == "number" then
			labeled(out, path, label, { kind = "field", key = "text", look = look.short, label = label, field = field_of(path, ""), done = function(how) if how == "enter" then o.send() elseif how == "escape" then o.leave() end end })
		elseif kind.is == "yes or no" then
			out[#out + 1] = { kind = "check", key = path, text = label, checked = answers[path] == "yes" and "true" or "false", set = function(is_on) answer(path, is_on and "yes" or nil) end }
		elseif kind.is == "optional" then
			local is_on = answers[path] == "yes"
			out[#out + 1] = { kind = "check", key = path, text = "Say: " .. label, checked = is_on and "true" or "false", set = function(now) answer(path, now and "yes" or nil) end }
			if is_on then add(out, kind.of, path .. ".", label) end
		elseif kind.is == "list" then
			local rows, inside = rows_of(path), {}
			--: is(inside, List(things.Thing))
			inside[1] = { kind = "text", key = "label", look = look.label, text = label }
			for i, row in ipairs(rows) do
				add(inside, kind.of, path .. "." .. row, label .. " " .. i)
				inside[#inside + 1] = { kind = "button", key = "remove" .. row, text = ("Remove No. %d"):format(i), press = function()
					local left = {} --: is(left, List(String))
					for _, one in ipairs(rows) do if one ~= row then left[#left + 1] = one end end
					answer(path, table.concat(left, " "))
				end }
			end
			inside[#inside + 1] = { kind = "button", key = "another", text = #rows == 0 and "Add one" or "Add another", press = function()
				local last = tonumber(rows[#rows] or "0") or 0
				answer(path, table.concat(rows, " ") .. (" %d"):format(last + 1))
			end }
			out[#out + 1] = { kind = "group", key = path, look = look.several, children = inside }
		elseif kind.is == "login" then
			labeled(out, path .. ".user", "User name", { kind = "field", key = "text", look = look.short, label = "User name", field = field_of(path .. ".user", "") })
			labeled(out, path .. ".password", "Password", { kind = "field", key = "text", look = look.short, label = "Password", field = field_of(path .. ".password", "a password"), done = function(how) if how == "enter" then o.send() elseif how == "escape" then o.leave() end end })
		elseif kind.is == "type" then
			local own = types[kind.name]
			if not own then return end
			if is_thing(types, kind.name) then
				local known = known_of(kind.name)
				if #known == 0 then
					labeled(out, path, label, { kind = "text", key = "none", look = look.note, text = "Nothing that fits was opened yet. Open one first; this stays as it is until then." })
				else
					labeled(out, path, label, { kind = "one_of", key = "which", label = label, source = source_of(path, known), value = answers[path], set = function(key) answer(path, key) end })
				end
			elseif own.is == "record" then
				for _, field in ipairs(own.fields) do add(out, field.kind, path .. "." .. field.name, words.label(field.name)) end
			elseif own.is == "choice" then
				local all = {} --: is(all, List(Pick))
				for i, one in ipairs(own.of) do all[i] = { key = one, text = words.label(one) } end
				labeled(out, path, label, { kind = "one_of", key = "which", label = label, source = source_of(path, all), value = answers[path], set = function(key) answer(path, key) end })
			else
				local all = {} --: is(all, List(Pick))
				for i, one in ipairs(own.of) do all[i] = { key = one, text = words.type(one) } end
				labeled(out, path, label, { kind = "one_of", key = "which", label = label, source = source_of(path, all), value = answers[path], set = function(key) answer(path, key) end })
				local chosen = answers[path]
				if chosen then add(out, { is = "type", name = chosen }, path .. "." .. chosen, label) end
			end
		else return end
	end
	--: is_function(add, { List(things.Thing), Kind, String, String }, {})

	local value_of
	-- What was filled in: nil and why, if something is missing.
	function value_of(kind, path, label)
		--: is(kind, Kind)
		--: is(path, String)
		--: is(label, String)
		if kind.is == "text" then return field_of(path, kind.holds):text(), nil
		elseif kind.is == "number" then
			local text = field_of(path, ""):text():match("^%s*(.-)%s*$") or ""
			local number = text:find("^[-+]?[%d.]+$") and tonumber(text) or nil
			if not number then return nil, label .. " has to be a number, such as 12 or 0.5." end
			return number, nil
		elseif kind.is == "yes or no" then return answers[path] == "yes", nil
		elseif kind.is == "just" then return kind.text, nil
		elseif kind.is == "optional" then
			if answers[path] ~= "yes" then return NULL, nil end
			return value_of(kind.of, path .. ".", label)
		elseif kind.is == "list" then
			local items = {} --: is(items, List(Json))
			for i, row in ipairs(rows_of(path)) do
				local one, why = value_of(kind.of, path .. "." .. row, label .. " " .. i)
				if one == nil then return nil, why end
				items[#items + 1] = one
			end
			return { is = "list", items = items }, nil
		elseif kind.is == "login" then
			return { is = "object", fields = { user_name = field_of(path .. ".user", ""):text(), password = field_of(path .. ".password", "a password"):text() } }, nil
		elseif kind.is == "type" then
			local own = types[kind.name]
			if not own then return nil, label .. " can't be filled in here." end
			local chosen = answers[path]
			if is_thing(types, kind.name) then
				for _, one in ipairs(o.known(kind.name)) do
					if one.at == chosen then
						local fields = { at = one.at } --: is(fields, Map(String, Json))
						-- What tells it from the others that would have fit.
						local record = types[one.type]
						for _, field in ipairs(record and record.is == "record" and record.fields or {}) do
							local just = field.kind
							if just.is == "just" then fields[field.name] = just.text else continue end
						end
						return { is = "object", fields = fields }, nil
					end
				end
				return nil, "Choose what " .. label .. " is."
			elseif own.is == "record" then
				local fields = {} --: is(fields, Map(String, Json))
				for _, field in ipairs(own.fields) do
					local one, why = value_of(field.kind, path .. "." .. field.name, words.label(field.name))
					if one == nil then return nil, why end
					fields[field.name] = one
				end
				return { is = "object", fields = fields }, nil
			elseif not chosen then return nil, "Choose what " .. label .. " is."
			elseif own.is == "choice" then return chosen, nil
			else return value_of({ is = "type", name = chosen }, path .. "." .. chosen, label) end
		else return nil, label .. " can't be filled in here." end
	end
	--: is_function(value_of, { Kind, String, String }, { Optional(Json), Optional(String) })

	return { things = function()
		local out = {} --: is(out, List(things.Thing))
		add(out, o.kind, "of", o.label)
		return out
	end, value = function() return value_of(o.kind, "of", o.label) end, ask = function()
		-- The first text that is there at once.
		local function first(kind, path)
			--: is(kind, Kind)
			--: is(path, String)
			if kind.is == "text" then
				field_of(path, kind.holds):ask()
				return true
			elseif kind.is == "number" then
				field_of(path, ""):ask()
				return true
			elseif kind.is == "type" then
				local own = types[kind.name]
				if own and not is_thing(types, kind.name) and own.is == "record" then
					for _, field in ipairs(own.fields) do if first(field.kind, path .. "." .. field.name) then return true end end
					return false
				else return false end
			else return false end
		end
		--: is_function(first, { Kind, String }, { Boolean })
		first(o.kind, "of")
	end }
end
--: is_function(M.new, { Options }, { Form })

return M
