-- What one window shows: a place, the way there, what one can do with it, and what is being done. It knows no interface: what there is comes as JSON with its types (everything.reach).
--
--   window.new(options) -> Window; options:
--     program: what all windows have in common, below. saved: what out() gave some time, or nil. place: where it begins, without saved
--     titled(text): what the window is called now. close(): it goes away
--   Window: page() -> what there is to see (ui.things). kept: ui.kept's. go(place). refresh(root): something was changed there. known() -> what of it can be given to functions
--     out() -> all of its state, for the next start. closed(): nobody shows it any more
--   Program: begins: which types ways begin with. find_known(wanted) -> as everything.form has it
--     opened(): what is on the start page. add(opened), take_off(place). open_window(place)
--     order(type), set_order(type, label): by which column lists of a type are sorted
--     changed(root): something was changed at or below this way; "" for anywhere. save(): the state is another one
local changes = require("things.changes")
local columns = require("everything.columns")
local described = require("web.described")
local forms = require("everything.form")
local json = require("web.json")
local keeping = require("ui.kept")
local kept_json = require("ui.kept_json")
local listed = require("everything.listed")
local look = require("everything.look")
local places = require("everything.places")
local reaching = require("everything.reach")
local results = require("results")
local spots = require("ui.place")
local things = require("ui.things")
local values = require("web.values")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: local Kind = described.Kind
--: local Place = places.Place
--: local Thing = things.Thing
--: Opened = { place = Place, type = String }
--: Program = { reach = reaching.Reach, begins = Map(String, String), words = words.Words, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), find_known = Function({ String }, { List(forms.Known) }), opened = Function({}, { List(Opened) }), add = Function({ Opened }, {}), take_off = Function({ Place }, {}), open_window = Function({ Place }, {}), order = Function({ String }, { Optional(String) }), set_order = Function({ String, String }, {}), changed = Function({ String }, {}), save = Function({}, {}), log = Function({ String }, {}) }
--: Options = { program = Program, saved = Optional(Json), place = Place, titled = Function({ String }, {}), close = Function({}, {}) }
--: Window = { page = Function({}, { things.Page }), kept = keeping.Kept, go = Function({ Place }, {}), refresh = Function({ String }, {}), known = Function({}, { List(forms.Known) }), out = Function({}, { Json }), closed = Function({}, {}), title = Function({}, { String }) }
-- A thing that something can be done with. at: with its hash, so that nothing is done to one that nobody has seen.
--: Target = { at = String, type = String, text = String, can = Set(String) }
-- What is there. path: in what is kept.
--: Now = { kind = Kind, value = Json, found = reaching.Found }
-- A function that is to be called: what it takes is being filled in, or whether it's really meant is asked.
-- others: with which the same is done after it, if there are several; then nothing is taken.
--: Asked = { others = Optional(List(Asked)), target = Target, can = described.Can, answers = Map(String, String), problem = Optional(String), is_sent = Boolean, form = Optional(forms.Form) }
--: Doing = { number = Number, label = String, asked = Asked, given = Optional(Json), state = OneOf("running", "done", "failed", "not now", "unclear", "stopped"), why = Optional(String), progress = Optional(results.Progress), stop = Function({}, {}), result = Optional(Place), text = Optional(String) }

local START = "Everything"
-- The type of a line of the start page.
local ON_START = "everything.window.OnStart"
-- So many letters of a text are shown.
local SHOWN = 64 * 1024
-- How deep what is in a thing is shown with it.
local DEEPEST = 2
-- So many places one can go back to.
local BACK = 100
-- How long after something was heard it's looked at again, as changes come in groups.
local AGAIN_MS = 150
local NONE = {} --: is(NONE, List(String))

local rule = look.of

local function names_of(value)
	--: is(value, Json)
	local can = {} --: is(can, Set(String))
	if not columns.is_object(value) then return can end
	local all = values.fields(value).can
	for _, one in ipairs(values.is_list(all) and values.items(all) or {}) do if type(one) == "string" then can[one] = true end end
	return can
end
--: is_function(names_of, { Json }, { Set(String) })

local function text_at(value, name)
	--: is(value, Json)
	--: is(name, String)
	if not columns.is_object(value) then return nil end
	local one = values.fields(value)[name]
	return type(one) == "string" and one or nil
end
--: is_function(text_at, { Json, String }, { Optional(String) })

-- Which thing on the start page something is in, or below.
local function root_of(way)
	--: is(way, String)
	return way:match("^open/[^/#]*") or ""
end

function M.new(o)
	--: is(o, Options)
	local program = o.program
	local reach, types = program.reach, program.reach.types
	local noted = changes.new()
	local before, stack, at = nil, { o.place }, 1
	--: is(before, Optional(keeping.Saved)); is(stack, List(Place)); is(at, Number)
	local asked, sure = nil, nil
	--: is(asked, Optional(Asked)); is(sure, Optional(Asked))
	local doings, last_number, is_closed = {}, 0, false
	--: is(doings, List(Doing))

	-- What was left -------------------------------------------------------------------------------------

	-- at, type and function of a form that was half filled in, until its type is known again.
	local saved = o.saved
	if saved ~= nil and columns.is_object(saved) then
		local own, all = values.fields(saved), {}
		--: is(all, List(Place))
		for _, one in ipairs(values.is_list(own.places) and values.items(own.places) or {}) do
			local place = places.read(one)
			if place then all[#all + 1] = place end
		end
		local number = own.at
		if #all > 0 then stack, at = all, type(number) == "number" and math.max(1, math.min(number, #all)) or #all end
		if own.kept ~= nil then before = kept_json.read(own.kept) end
		local form = own.form
		if form ~= nil and columns.is_object(form) then
			local f, answers, can = values.fields(form), {}, {}
			--: is(answers, Map(String, String)); is(can, Set(String))
			local where, type_, name, text = text_at(form, "at"), text_at(form, "type"), text_at(form, "name"), text_at(form, "text")
			if columns.is_object(f.answers) then for key, one in pairs(values.fields(f.answers)) do if type(one) == "string" then answers[key] = one end end end
			for _, record in ipairs(columns.records(types, type_ or "")) do
				for _, one in ipairs(record.functions) do
					if where and type_ and one.name == name then
						can[one.name] = true
						asked = { others = nil, target = { at = where, type = type_, text = text or "", can = can }, can = one, answers = answers, problem = nil, is_sent = false, form = nil }
					end
				end
			end
		end
	end
	local kept = keeping.new(before)

	-- What is there -------------------------------------------------------------------------------------

	local now, trouble, token, running, follows, lists = nil, nil, 0, {}, false, {}
	--: is(now, Optional(Now)); is(trouble, Optional(String)); is(token, Number); is(running, List(results.Running)); is(lists, Map(String, listed.Listed))
	-- Names of lists that functions tell, in the order of the interface; which of them have told something, and what went wrong with others.
	local told_lists, troubles = {}, {}
	--: is(told_lists, List(String)); is(troubles, Map(String, String))

	-- Where the page that was left stood, until it's there again.
	local stood = before and kept:place("/main/all"):out() --: is(stood, Optional(spots.At))
	-- What comes next is a thing's first page, which has begun while only the way to it was there.
	local function begin()
		if now then return end
		kept:forget("/main")
		local there = stood
		if there then kept:place("/main/all"):set(there) end
		stood = nil
	end

	local function place() return stack[at] or places.start end
	--: is_function(place, {}, { Place })
	local function tell()
		noted:wrote("page")
		program.save()
	end

	local function crumbs() return places.crumbs(place(), types, program.begins) end
	--: is_function(crumbs, {}, { List(places.Crumb) })
	local function title()
		local all = crumbs()
		local last = all[#all]
		return last and last.text or START
	end
	--: is_function(title, {}, { String })

	local load, go
	local function stop_all()
		local all = running
		running = {}
		for _, one in ipairs(all) do one.stop() end
	end

	-- Whether the first list that comes gets the keys: in a place that a person has just gone to.
	local wants_keys = false

	-- By which column: as the person said, or else by name where names are what tells them apart, as lists of those come in any order.
	local function order_of(type_)
		--: is(type_, String)
		local by = program.order(type_)
		if by then return by ~= "" and by or nil end
		for _, record in ipairs(columns.records(types, type_)) do if record.key == "name" then return "Name" end end
		return nil
	end
	--: is_function(order_of, { String }, { Optional(String) })

	local function put_list(path, kind, name, items, losses, more, opens)
		--: is(path, String)
		--: is(kind, Kind)
		--: is(name, String)
		--: is(items, List(Json))
		--: is(losses, List(Json))
		--: is(more, Optional(String))
		--: is(opens, Function({ Json, Number }, {}))
		local known = lists[path]
		if not known then
			local of = columns.type_name(kind) or ""
			known = listed.new({ types = types, kind = kind, name = name, kept = kept:under("list " .. places.key(place()) .. " " .. path), words = program.words, open = opens,
				order = function() return order_of(of) end,
				read_more = function(more_at, told)
					running[#running + 1] = reach.call(more_at, "list_more", nil, function(result)
						if result.is == "done" then told(results.done(result.value.value)) else told(result) end
					end)
				end })
			lists[path] = known
		end
		known.put(items, losses, more)
		if wants_keys and not asked and #items > 0 then
			wants_keys = false
			known.ask()
		end
	end

	-- What is in a list has an address, or is found from where the list is.
	local function opener_of(here, before_it)
		--: is(here, Place)
		--: is(before_it, List(String))
		return function(item, number)
			local where = text_at(item, "at")
			if where then return go(places.of(where)) end
			local inside = { unpack(before_it) } --: is(inside, List(String))
			inside[#inside + 1] = tostring(number)
			go({ at = here.at, name = here.name, given = here.given, inside = inside })
		end
	end
	--: is_function(opener_of, { Place, List(String) }, { Function({ Json, Number }, {}) })

	-- Finds all lists in a value. path: of the names that lead there.
	local function find_lists(kind, value, path, name, deep)
		--: is(kind, Kind)
		--: is(value, Optional(Json))
		--: is(path, List(String))
		--: is(name, String)
		--: is(deep, Number)
		if value == nil or values.is_nil(value) then return end
		if kind.is == "optional" then return find_lists(kind.of, value, path, name, deep)
		elseif kind.is == "with losses" then return find_lists(kind.of, columns.is_object(value) and values.fields(value).value or nil, path, name, deep)
		elseif kind.is == "list" or kind.is == "part" then
			local here, items, losses, more, inside = place(), value, {}, nil, { unpack(path) }
			--: is(items, Optional(Json)); is(losses, List(Json)); is(more, Optional(String)); is(inside, List(String))
			if columns.is_object(value) then
				local f = values.fields(value)
				items, more = f.items, text_at(value, "more")
				if values.is_list(f.losses) then losses = values.items(f.losses) end
				inside[#inside + 1] = "items"
			end
			if not values.is_list(items) then return end
			local from = { at = here.at, name = here.name, given = here.given, inside = NONE } --: is(from, Place)
			local steps = { unpack(here.inside) } --: is(steps, List(String))
			for _, one in ipairs(inside) do steps[#steps + 1] = one end
			put_list(table.concat(path, "/"), kind.of, name, values.items(items), losses, more, opener_of(from, steps))
		elseif kind.is == "type" and deep < DEEPEST then
			if not columns.is_object(value) then return end
			for _, record in ipairs(columns.records(types, columns.type_of(types, kind.name, value))) do
				for _, field in ipairs(record.fields) do
					local steps = { unpack(path) } --: is(steps, List(String))
					steps[#steps + 1] = field.name
					find_lists(field.kind, values.fields(value)[field.name], steps, words.label(field.name), deep + 1)
				end
			end
		else return end
	end

	-- What is in a value that says beside it what was lost.
	local function values_of_loss(kind, value)
		--: is(kind, Kind)
		--: is(value, Json)
		if kind.is == "with losses" then return columns.is_object(value) and values.fields(value).value or nil else return value end
	end
	--: is_function(values_of_loss, { Kind, Json }, { Optional(Json) })

	-- From a value to what is in it, by the names and numbers that lead there.
	local function step_into(kind, value, inside)
		--: is(kind, Kind)
		--: is(value, Json)
		--: is(inside, List(String))
		local own, there = kind, value --: is(own, Optional(Kind)); is(there, Optional(Json))
		for _, step in ipairs(inside) do
			if not own or there == nil then return nil, nil end
			there = values_of_loss(own, there)
			local bare = places.bare(own)
			if not bare or there == nil then return nil, nil end
			if bare.is == "list" or bare.is == "part" then
				if step == "items" then
					there = columns.is_object(there) and values.fields(there).items or nil
				else
					own, there = bare.of, values.is_list(there) and values.items(there)[tonumber(step) or 0] or nil
				end
			elseif bare.is == "type" and columns.is_object(there) then
				own = nil
				for _, record in ipairs(columns.records(types, columns.type_of(types, bare.name, there))) do for _, field in ipairs(record.fields) do if field.name == step then own = field.kind end end end
				there = values.fields(there)[step]
			else return nil, nil end
		end
		return own, there
	end
	--: is_function(step_into, { Kind, Json, List(String) }, { Optional(Kind), Optional(Json) })

	local function refresh_soon()
		local mine = token
		program.wake(function() if mine == token and not is_closed then load(true) end end, program.now_ms() + AGAIN_MS)
	end

	-- is_again: what is seen stays until the new is there. is_same: also here, as it's the same thing that is somewhere else now.
	function load(is_again, is_same)
		--: is(is_again, Boolean)
		--: is(is_same, Optional(Boolean))
		local here = place()
		if not is_again then
			token = token + 1
			stop_all()
			if not is_same then now = nil end
			trouble, follows, lists, told_lists, troubles = nil, false, {}, {}, {}
			o.titled(title())
		end
		local mine = token
		tell()
		local function wrong(result)
			--: is(result, results.Trouble)
			now, lists, told_lists = nil, {}, {}
			trouble = results.why(result)
			tell()
		end
		local function is_over() return mine ~= token or is_closed end
		running[#running + 1] = reach.find(here.at == "" and "open" or here.at, function(result)
			if is_over() then return end
			if result.is ~= "done" then return wrong(result) end
			local found = result.value
			if here.at == "" then
				begin()
			now, trouble = { kind = { is = "type", name = found.type }, value = found.value, found = found }, nil
				local lines, all = {}, program.opened()
				--: is(lines, List(Json))
				for i, one in ipairs(all) do
					local names = places.crumbs(one.place, types, program.begins)
					local last, line = names[#names], {} --: is(line, Map(String, Json))
					line.name, line.what = last and last.text or one.place.at, words.type(one.type)
					lines[i] = { is = "object", fields = line }
				end
				put_list("opened", { is = "type", name = ON_START }, "What you opened", lines, {}, nil, function(_, number)
					local one = all[number]
					if one then go(one.place) end
				end)
				local first = columns.records(types, found.type)[1]
				local begins = first and first.functions[1]
				if begins and #all == 0 and not kept:focus() then kept:set_focus("/actions/" .. begins.name, true) end
				return tell()
			end
			local name = here.name
			if name then
				local gives = nil --: is(gives, Optional(Kind))
				for _, record in ipairs(columns.records(types, found.type)) do for _, one in ipairs(record.functions) do if one.name == name then gives = one.gives end end end
				local kind = gives
				if not kind then return wrong(results.failed("It can't do this any more.")) end
				running[#running + 1] = reach.call(found.at, name, here.given, function(got)
					if is_over() then return end
					if got.is ~= "done" then return wrong(got) end
					local own, there = step_into(kind, got.value.value, here.inside)
					if not own or there == nil then return wrong(results.failed("It isn't there any more. Look again at what it was in.")) end
					local address = text_at(there, "at")
					if address then
						stack[at] = places.of(address)
						return load(false)
					end
					begin()
					now, trouble = { kind = own, value = there, found = found }, nil
					find_lists(own, there, {}, title(), 0)
					tell()
				end)
				return
			end
			begin()
			now, trouble = { kind = { is = "type", name = found.type }, value = found.value, found = found }, nil
			find_lists(now.kind, found.value, {}, title(), 0)
			local can = names_of(found.value)
			for _, record in ipairs(columns.records(types, found.type)) do
				for _, one in ipairs(record.functions) do
					local gives, path = one.gives, "~" .. one.name
					if can[one.name] and one.does == "reads" and not one.takes then
						if one.way == "listed" and gives.is == "part" then
							local is_there = false
							for _, known in ipairs(told_lists) do is_there = is_there or known == path end
							if not is_there then told_lists[#told_lists + 1] = path end
							running[#running + 1] = reach.call(found.at, one.name, nil, function(got)
								if is_over() then return end
								if got.is ~= "done" then
									troubles[path] = results.why(got)
									return tell()
								end
								troubles[path] = nil
								local part = values.fields(got.value.value)
								local from = { at = here.at, name = one.name, given = nil, inside = NONE } --: is(from, Place)
								put_list(path, gives.of, words.label(one.name), values.items(part.items), values.is_list(part.losses) and values.items(part.losses) or {}, text_at(got.value.value, "more"), opener_of(from, { "items" }))
								tell()
							end)
						elseif one.way == "followed" and not is_again then
							follows = true
							running[#running + 1] = reach.follow(found.at, one.name, function(heard)
								if is_over() then return end
								if heard.is == "heard" then refresh_soon() elseif heard.is == "started" then
									if heard.can_have_missed_some then refresh_soon() end
								else return end
							end)
						end
					end
				end
			end
			tell()
		end)
	end

	function go(to)
		--: is(to, Place)
		if places.key(to) == places.key(place()) then return load(true) end
		for i = at + 1, #stack do stack[i] = nil end
		stack[#stack + 1] = to
		wants_keys = true
		while #stack > BACK do table.remove(stack, 1) end
		at = #stack
		-- Another thing is seen from its beginning.
		stood = nil
		kept:forget("/list")
		load(false)
	end
	local function move(by)
		--: is(by, Number)
		local to = at + by
		if not stack[to] then return end
		at, wants_keys, stood = to, true, nil
		load(false)
	end

	-- Doing something ----------------------------------------------------------------------------------------

	local function label_of(target, can)
		--: is(target, Target)
		--: is(can, described.Can)
		return words.label(can.name) .. (target.text ~= "" and target.text ~= START and ": " .. target.text or "")
	end
	--: is_function(label_of, { Target, described.Can }, { String })

	local function label_of_asked(one)
		--: is(one, Asked)
		local others = one.others
		return others and ("%s: %d things"):format(words.label(one.can.name), #others + 1) or label_of(one.target, one.can)
	end
	--: is_function(label_of_asked, { Asked }, { String })

	-- What came of it, in short.
	local function short(kind, value)
		--: is(kind, Kind)
		--: is(value, Json)
		if type(value) ~= "table" then return program.words.of("", value) end
		for _, column in ipairs(columns.of(types, kind)) do
			local one = columns.value(value, column)
			if type(one) == "string" and column.name ~= "is" then return words.line(one) end
		end
		return nil
	end
	--: is_function(short, { Kind, Json }, { Optional(String) })

	-- Where something was asked, which gets the keys again when all dialogs about it are closed: the list, if it was in a menu, as that is gone by then, or else what had them.
	local came_from, had_keys = nil, nil --: is(came_from, Optional(listed.Listed)); is(had_keys, Optional(String))
	local function give_back()
		local list, name = came_from, had_keys
		came_from, had_keys = nil, nil
		if list then list.ask() elseif name then kept:state():ask(name) end
	end
	local function comes_from(list)
		--: is(list, Optional(listed.Listed))
		local focus = kept:focus()
		came_from, had_keys = list, not list and focus and focus.path or nil
	end
	--: is_function(comes_from, { Optional(listed.Listed) }, {})

	local function close_form()
		asked = nil
		kept:forget("form")
		give_back()
		tell()
	end

	-- After a thing that is shown was changed, it can be at another address, such as one with its new name.
	local function follow_thing(target, value, address)
		--: is(target, Target)
		--: is(value, Json)
		--: is(address, String)
		local key = columns.key(types, { is = "type", name = target.type }, value)
		if place().at ~= places.of(target.at).at then return end
		local here, mine = place(), token
		local beside = key and reach.way_beside(here.at, key) or address
		reach.find(beside, function(result)
			if mine ~= token or is_closed then return end
			stack[at] = places.of(result.is == "done" and beside or address)
			load(false, true)
		end)
	end

	local function forget(doing)
		--: is(doing, Doing)
		local left = {} --: is(left, List(Doing))
		for _, other in ipairs(doings) do if other ~= doing then left[#left + 1] = other end end
		doings = left
		tell()
	end

	local function perform(one, given)
		--: is(one, Asked)
		--: is(given, Optional(Json))
		local target, can = one.target, one.can
		last_number = last_number + 1
		local doing = { number = last_number, label = label_of_asked(one), asked = one, given = given, state = "running", why = nil, progress = nil, stop = function() end, result = nil, text = nil }
		--: is(doing, Doing)
		-- What went well before is no news any more.
		local left = {} --: is(left, List(Doing))
		for _, other in ipairs(doings) do if other.state ~= "done" and other.label ~= doing.label or other.state == "running" then left[#left + 1] = other end end
		left[#left + 1] = doing
		doings = left
		local others = one.others
		if others then
			local all, wrong, roots = { one, unpack(others) }, {}, {}
			--: is(all, List(Asked)); is(wrong, List(Asked)); is(roots, Set(String))
			local is_halted = false
			local worst = nil --: is(worst, Optional(OneOf("failed", "not now", "unclear")))
			local function finish(from)
				--: is(from, Number)
				for i = from, #all do wrong[#wrong + 1] = all[i] end
				local first = table.remove(wrong, 1)
				doing.text = ("%d of %d"):format(first and #all - #wrong - 1 or #all, #all)
				if first then
					-- Only those are left to be tried again.
					local again = { others = #wrong > 0 and wrong or nil, target = first.target, can = first.can, answers = first.answers, problem = nil, is_sent = false, form = nil } --: is(again, Asked)
					doing.asked = again
				end
				for root in pairs(roots) do program.changed(root) end
				tell()
			end
			local function step(i)
				--: is(i, Number)
				local its = all[i]
				if not its then
					doing.state = worst or "done"
					return finish(i)
				end
				doing.text = ("%d of %d"):format(i - 1, #all)
				noted:wrote("page")
				-- Not from inside: many that answer at once would go deeper each time.
				local function go_on() program.wake(function()
					if is_closed then return end
					if is_halted and all[i + 1] then
						doing.state = "stopped"
						return finish(i + 1)
					end
					step(i + 1)
				end, program.now_ms()) end
				local run = reach.call(its.target.at, its.can.name, nil, function(result)
					roots[root_of(its.target.at)] = true
					if result.is == "done" then go_on()
					elseif result.is == "stopped" then
						doing.state = "stopped"
						finish(i)
					else
						-- Of several that went wrong, the worst counts: nobody knowing is worse than nothing having happened.
						if worst ~= "unclear" then worst = result.is end
						doing.why = (doing.why and doing.why .. " " or "") .. its.target.text .. ": " .. results.why(result)
						wrong[#wrong + 1] = its
						go_on()
					end
				end)
				doing.stop = function()
					is_halted = true
					run.stop()
				end
			end
			return step(1)
		end
		one.is_sent = true
		local run = reach.call(target.at, can.name, given, function(result)
			doing.state, one.is_sent = result.is, false
			if result.is ~= "done" then
				if result.is == "stopped" then return tell() end
				doing.why = results.why(result)
				-- As long as the form is there, it's said in it. Whether to do something again that may have happened, is asked below it.
				local is_open = asked == one
				if is_open and doing.state ~= "unclear" then
					one.problem = doing.why
					forget(doing)
				elseif is_open then close_form() end
				-- Something of it can have happened.
				program.changed(root_of(target.at))
				return tell()
			end
			local value = result.value.value
			local address = text_at(value, "at")
			if asked == one then close_form() end
			doing.text = short(can.gives, value)
			if address then
				local gives = columns.type_name(can.gives)
				-- The same thing, as it is after the change, is where it was.
				if gives and columns.type_of(types, gives, value) == target.type then follow_thing(target, value, address) else doing.result = places.of(address) end
			end
			program.changed(root_of(target.at))
			tell()
		end)
		doing.stop = run.stop
		local follow_progress = run.follow_progress
		if follow_progress then follow_progress(function(progress)
			doing.progress = progress
			noted:wrote("page")
		end) end
		tell()
	end

	-- What only reads leads to a place.
	local function read(one, given)
		--: is(one, Asked)
		--: is(given, Optional(Json))
		local target, can = one.target, one.can
		local to = { at = places.of(target.at).at, name = can.name, given = given, inside = NONE } --: is(to, Place)
		if can.takes == nil then return go(to) end
		one.is_sent = true
		tell()
		reach.call(target.at, can.name, given, function(result)
			one.is_sent = false
			if asked ~= one or is_closed then return end
			if result.is ~= "done" then
				one.problem = results.why(result)
				return tell()
			end
			local address = text_at(result.value.value, "at")
			if address then
				to = places.of(address)
				local type_ = columns.type_name(can.gives)
				if places.of(target.at).at == "open" and type_ then program.add({ place = to, type = columns.type_of(types, type_, result.value.value) }) end
			end
			close_form()
			go(to)
		end)
	end

	local function start(one, given)
		--: is(one, Asked)
		--: is(given, Optional(Json))
		if one.can.does == "reads" then return read(one, given) end
		local destroys = one.can.destroys
		for _, other in ipairs(one.others or {}) do destroys = destroys or other.can.destroys end
		if destroys then
			sure = { others = one.others, target = one.target, can = one.can, answers = one.answers, problem = nil, is_sent = false, form = one.form }
			return tell()
		end
		perform(one, given)
	end

	local function send()
		local one = asked
		local form = one and one.form
		if not one or not form or one.is_sent then return end
		local value, why = form.value()
		one.problem = why
		if value == nil then return tell() end
		start(one, value)
	end

	local function form_of(one)
		--: is(one, Asked)
		local known, takes = one.form, one.can.takes
		if known or not takes then return known end
		local new = forms.new({ kind = takes, label = words.label(one.can.name), types = types, known = program.find_known, kept = kept:under("form"), answers = one.answers, now_ms = program.now_ms, changed = tell, send = send, leave = close_form })
		one.form = new
		return new
	end
	--: is_function(form_of, { Asked }, { Optional(forms.Form) })

	local function act(target, can)
		--: is(target, Target)
		--: is(can, described.Can)
		local answers = {} --: is(answers, Map(String, String))
		local one = { others = nil, target = target, can = can, answers = answers, problem = nil, is_sent = false, form = nil } --: is(one, Asked)
		if not can.takes then return start(one, nil) end
		kept:forget("form")
		asked = one
		local form = form_of(one)
		if form then form.ask() end
		tell()
	end

	local function target_of(type_, value, text)
		--: is(type_, String)
		--: is(value, Json)
		--: is(text, String)
		local address = text_at(value, "at")
		if not address then return nil end
		return { at = address, type = columns.type_of(types, type_, value), text = text, can = names_of(value) }
	end
	--: is_function(target_of, { String, Json, String }, { Optional(Target) })

	-- What a person can call there: not what is shown by itself.
	local function functions_of(target)
		--: is(target, Target)
		local all = {} --: is(all, List(described.Can))
		for _, record in ipairs(columns.records(types, target.type)) do
			for _, one in ipairs(record.functions) do
				if target.can[one.name] and one.way ~= "followed" and not (one.way == "listed" and one.does == "reads" and not one.takes) then all[#all + 1] = one end
			end
		end
		return all
	end
	--: is_function(functions_of, { Target }, { List(described.Can) })
	local function written(can) return words.label(can.name) .. (can.takes and "…" or "") end
	--: is_function(written, { described.Can }, { String })

	-- Showing it -----------------------------------------------------------------------------------------------

	local function buttons(out, target, key)
		--: is(out, List(Thing))
		--: is(target, Target)
		--: is(key, String)
		local all = {} --: is(all, List(Thing))
		for i, one in ipairs(functions_of(target)) do
			all[i] = { kind = "button", key = one.name, look = place().at == "" and i == 1 and look.sheet.first or nil, text = written(one), press = function()
				comes_from(nil)
				act(target, one)
			end }
		end
		if #all > 0 then out[#out + 1] = { kind = "group", key = key, look = look.sheet.actions, children = all } end
	end

	local function items_of(target, list)
		--: is(target, Target)
		--: is(list, listed.Listed)
		local all = {} --: is(all, List(things.Item))
		for i, one in ipairs(functions_of(target)) do all[i] = { key = one.name, text = written(one), press = function()
			comes_from(list)
			act(target, one)
		end } end
		return all
	end
	--: is_function(items_of, { Target, listed.Listed }, { List(things.Item) })

	-- What can be done with the lines that are chosen.
	local function menu_of(list)
		--: is(list, listed.Listed)
		return function()
			local chosen, all, type_ = list.chosen(), {}, columns.type_name(list.kind)
			--: is(all, List(things.Item))
			local item = chosen[1]
			if item == nil or not type_ then return { { key = "none", text = "Choose something first", off = true } } end
			if type_ == ON_START then
				local name = text_at(item, "name")
				for _, one in ipairs(program.opened()) do
					local names = places.crumbs(one.place, types, program.begins)
					local last = names[#names]
					if last and last.text == name then
						return { { key = "open", text = "Open", press = function() go(one.place) end }, { key = "window", text = "Open in a new window", press = function() program.open_window(one.place) end },
							{ key = "off", text = "Take off this page", line = true, press = function() program.take_off(one.place) end } }
					end
				end
				return {}
			end
			local target = target_of(type_, item, short(list.kind, item) or "")
			if #chosen == 1 and target then
				local to = places.of(target.at)
				all = { { key = "open", text = "Open", press = function() go(to) end }, { key = "window", text = "Open in a new window", press = function() program.open_window(to) end } }
				for i, one in ipairs(items_of(target, list)) do
					if i == 1 then one.line = true end
					all[#all + 1] = one
				end
				for _, record in ipairs(columns.records(types, target.type)) do
					for _, field in ipairs(record.fields) do
						local inner, value = columns.type_name(field.kind), values.fields(item)[field.name]
						local deeper = inner and value ~= nil and target_of(inner, value, target.text) or nil
						if deeper then
							local own = items_of(deeper, list)
							if #own > 0 then all[#all + 1] = { key = "in " .. field.name, text = words.label(field.name), line = true, items = function() return own end } end
						end
					end
				end
				return all
			end
			-- Of several, what each of them can without asking for anything. The same name can mean more in one of them, so each has its own.
			for _, one in ipairs(target and functions_of(target) or {}) do
				local each = {} --: is(each, List(Asked))
				for _, other in ipairs(chosen) do
					local its = target_of(type_, other, short(list.kind, other) or "")
					for _, can in ipairs(its and functions_of(its) or {}) do
						if its and can.name == one.name and not can.takes and can.does ~= "reads" then
							local answers = {} --: is(answers, Map(String, String))
							each[#each + 1] = { others = nil, target = its, can = can, answers = answers, problem = nil, is_sent = false, form = nil }
						end
					end
				end
				if #each == #chosen then
					all[#all + 1] = { key = one.name, text = ("%s (%d)"):format(written(one), #each), press = function()
						local first = table.remove(each, 1)
						if first then
							first.others = each
							comes_from(list)
							start(first, nil)
						end
					end }
				end
			end
			if #all == 0 then all[1] = { key = "none", text = "Nothing that can be done with all of them at once", off = true } end
			return all
		end
	end
	--: is_function(menu_of, { listed.Listed }, { Function({}, { List(things.Item) }) })

	local function add_losses(out, losses)
		--: is(out, List(Thing))
		--: is(losses, List(Json))
		for i, one in ipairs(losses) do
			out[#out + 1] = { kind = "text", key = "loss" .. i, look = rule("trouble"), text = "Missing: " .. (text_at(one, "what") or "") .. ". " .. (text_at(one, "why") or "") }
		end
	end

	-- The line above a table, with what its columns are called.
	local function head_of(list)
		--: is(list, listed.Listed)
		local shown, cells = list.columns(), {}
		--: is(cells, List(Thing))
		for i, one in ipairs(shown) do cells[i] = { kind = "text", key = "column" .. i, look = rule("cell" .. i), text = one.label } end
		return { kind = "group", key = "columns", look = rule("columns" .. #shown), children = cells }
	end
	--: is_function(head_of, { listed.Listed }, { Thing })

	local function add_list(out, path, list)
		--: is(out, List(Thing))
		--: is(path, String)
		--: is(list, listed.Listed)
		if list.count() == 0 then out[#out + 1] = { kind = "text", key = "empty", look = rule("note"), text = "Nothing is in it." } else
			out[#out + 1] = head_of(list)
			out[#out + 1] = list.table("table " .. path, at, menu_of(list))
		end
		add_losses(out, list.losses())
		local why = list.trouble()
		if why then out[#out + 1] = { kind = "text", key = "more", look = rule("trouble"), text = "The rest can't be read: " .. why } end
	end

	local function add_text(out, text)
		--: is(out, List(Thing))
		--: is(text, String)
		if not json.is_utf8(text) or text:find("%z") then
			out[#out + 1] = { kind = "text", key = "binary", look = rule("note"), text = ("%s that aren't text."):format(program.words.of("size_bytes", #text) or "") }
			return
		end
		local first = #text > SHOWN and text:sub(1, SHOWN):gsub("[\192-\255]?[\128-\191]*$", "") or text
		if #first < #text then
			out[#out + 1] = { kind = "text", key = "part", look = rule("note"), text = ("The first %s of %s."):format(program.words.of("size_bytes", #first) or "", program.words.of("size_bytes", #text) or "") }
		end
		out[#out + 1] = first == "" and { kind = "text", key = "empty", look = rule("note"), text = "It's empty." } or { kind = "text", key = "text", look = rule("written"), text = first }
	end

	local function add_value(out, kind, value, path, text, deep)
		--: is(out, List(Thing))
		--: is(kind, Kind)
		--: is(value, Optional(Json))
		--: is(path, List(String))
		--: is(text, String)
		--: is(deep, Number)
		if value == nil or values.is_nil(value) then return end
		if kind.is == "optional" then return add_value(out, kind.of, value, path, text, deep)
		elseif kind.is == "with losses" then
			if not columns.is_object(value) then return end
			local f = values.fields(value)
			add_value(out, kind.of, f.value, path, text, deep)
			return add_losses(out, values.is_list(f.losses) and values.items(f.losses) or {})
		elseif kind.is == "nothing" then out[#out + 1] = { kind = "text", key = "nothing", look = rule("note"), text = "Done. There is nothing more to say of it." }
		elseif kind.is == "loss" then add_losses(out, { value })
		elseif kind.is == "login" then return
		elseif kind.is == "list" or kind.is == "part" then
			local list = lists[table.concat(path, "/")]
			if list then add_list(out, table.concat(path, "/"), list) end
		elseif kind.is == "type" then
			if type(value) == "string" then return add_text(out, value) end
			if not columns.is_object(value) then return end
			local own, type_ = values.fields(value), columns.type_of(types, kind.name, value)
			local target = target_of(kind.name, value, text)
			-- What takes a single line comes first.
			local after = {} --: is(after, List(Thing))
			for _, record in ipairs(columns.records(types, type_)) do
				for _, field in ipairs(record.fields) do
					local one, bare = own[field.name], places.bare(field.kind)
					if one == nil or values.is_nil(one) or not bare then continue end
					local label = field.name == "is" and "Kind" or words.label(field.name)
					local line = program.words.of(field.name, one)
					-- That is the heading already.
					if deep == 0 and #path == 0 and line == text then continue end
					local is_long = type(one) == "string" and (#one > 200 or one:find("\n") ~= nil or not json.is_utf8(one))
					if line and not is_long then
						out[#out + 1] = { kind = "group", key = field.name, look = look.sheet.field_line, children = { { kind = "text", key = "label", look = rule("label"), text = label }, { kind = "text", key = "value", look = rule("value"), text = line } } }
					elseif values.is_list(one) and #values.items(one) == 0 then continue
					elseif deep + 1 < DEEPEST or line then
						local inner, steps = { { kind = "heading", key = "name", look = look.sheet.name, text = label } }, { unpack(path) }
						--: is(inner, List(Thing)); is(steps, List(String))
						steps[#steps + 1] = field.name
						add_value(inner, field.kind, one, steps, text, deep + 1)
						after[#after + 1] = { kind = "group", key = field.name, look = look.sheet.part, children = inner }
					else
						local address, here, steps = text_at(one, "at"), place(), {}
						--: is(steps, List(String))
						for _, step in ipairs(here.inside) do steps[#steps + 1] = step end
						for _, step in ipairs(path) do steps[#steps + 1] = step end
						steps[#steps + 1] = field.name
						after[#after + 1] = { kind = "button", key = field.name, text = label, press = function() go(address and places.of(address) or { at = here.at, name = here.name, given = here.given, inside = steps }) end }
					end
				end
			end
			-- Those of the thing that is shown stand at the top.
			if target and deep > 0 then buttons(out, target, "actions") end
			for _, one in ipairs(after) do out[#out + 1] = one end
		elseif type(value) == "string" then add_text(out, value)
		else out[#out + 1] = { kind = "text", key = "value", text = program.words.of("", value) or "" } end
	end

	-- is_beside: in a line that is there anyway.
	local function doing_of(one, is_beside)
		--: is(one, Doing)
		--: is(is_beside, Boolean)
		local progress, text = one.progress, one.label
		--: is(text, String)
		local all = {} --: is(all, List(Thing))
		local function again()
			forget(one)
			if one.asked.can.takes then
				asked = one.asked
				one.asked.problem = one.why
				return tell()
			end
			start(one.asked, one.given)
		end
		if one.state == "running" then
			text = text .. " …" .. (one.text and " " .. one.text or "")
			if progress then
				local total = progress.total
				local function count(number)
					--: is(number, Number)
					return progress.unit == "bytes" and (program.words.of("size_bytes", number) or "") or ("%.0f"):format(number) .. " " .. progress.unit
				end
				--: is_function(count, { Number }, { String })
				text = text .. " " .. count(progress.done) .. (total and " of " .. count(total) or "")
			end
			all[1] = { kind = "button", key = "stop", text = "Stop", press = one.stop }
		else
			local why = one.why and ": " .. one.why or ""
			if one.text and one.state ~= "done" then why = " with all of them, only with " .. one.text .. why end
			if one.state == "done" then text = text .. " — done" .. (one.text and one.text ~= one.asked.target.text and ": " .. one.text or "")
			elseif one.state == "stopped" then text = text .. (one.text and " — stopped: done with " .. one.text or " — stopped, and nothing was done")
			elseif one.state == "failed" then text = text .. " — this didn't work" .. why
			elseif one.state == "not now" then text = text .. " — not possible at the moment" .. why
			else text = text .. " — nobody knows whether this happened" .. why .. ". Doing it again could be doing it twice." end
			local result = one.result
			if result and places.key(result) ~= places.key(place()) then all[#all + 1] = { kind = "button", key = "show", text = "Show it", press = function() go(result) end } end
			if one.state ~= "done" then all[#all + 1] = { kind = "button", key = "again", text = one.asked.can.takes and "Change it and try again" or "Try again", press = again } end
			all[#all + 1] = { kind = "button", key = "forget", text = "OK", label = "OK, hide this", press = function() forget(one) end }
		end
		table.insert(all, 1, { kind = "text", key = "said", text = text, live = one.state == "failed" and "alert" or "status", done = progress and progress.total and one.state == "running" and math.min(1, progress.done / math.max(1, progress.total)) or nil, label = one.label })
		return { kind = "group", key = "doing" .. one.number, look = is_beside and look.sheet.beside or (one.state == "running" or one.state == "done" or one.state == "stopped") and look.sheet.doing or look.sheet.went_wrong, children = all }
	end
	--: is_function(doing_of, { Doing, Boolean }, { Thing })

	local function dialogs()
		local all, one, other = {}, asked, sure
		--: is(all, List(things.Dialog))
		if one then
			local children = { { kind = "heading", key = "title", look = rule("title"), text = label_of(one.target, one.can) } } --: is(children, List(Thing))
			local form = form_of(one)
			for _, thing in ipairs(form and form.things() or {}) do children[#children + 1] = thing end
			children[#children + 1] = { kind = "text", key = "problem", look = rule("trouble"), text = one.problem or "", live = "alert" }
			children[#children + 1] = { kind = "group", key = "answers", look = look.sheet.answers, children = {
				{ kind = "button", key = "send", look = look.sheet.first, text = one.is_sent and "One moment…" or words.label(one.can.name), off = one.is_sent, press = send },
				{ kind = "button", key = "cancel", text = "Cancel", press = close_form },
			} }
			all[1] = { kind = "dialog", key = "form", look = look.sheet.dialog, name = label_of(one.target, one.can), open = sure == nil, close = close_form, children = children }
		end
		if other then
			local function no()
				sure = nil
				if not asked then give_back() end
				tell()
			end
			local which, more = other.target.text, other.others or {}
			for i, its in ipairs(more) do if i < 10 then which = which .. ", " .. its.target.text end end
			if #more > 9 then which = ("%s, and %d more"):format(which, #more - 9) end
			all[#all + 1] = { kind = "dialog", key = "sure", look = look.sheet.dialog, name = "Really?", open = true, close = no, children = {
				{ kind = "heading", key = "title", look = rule("title"), text = label_of_asked(other) },
				{ kind = "text", key = "which", look = rule("note"), text = which },
				{ kind = "text", key = "what", text = "What is gone after this can't be brought back from here." },
				{ kind = "group", key = "answers", look = look.sheet.answers, children = {
					{ kind = "button", key = "no", text = "Leave it as it is", press = no },
					{ kind = "button", key = "yes", text = written(other.can):gsub("…$", ""), press = function()
						sure = nil
						local form = other.form
						local given = nil --: is(given, Optional(Json))
						if form then given = form.value() end
						-- The form belongs to what was asked before.
						perform(asked and asked.form == form and form and asked or other, given)
						if not asked then give_back() end
					end },
				} },
			} }
		end
		return all
	end
	--: is_function(dialogs, {}, { List(things.Dialog) })

	local function menu()
		local all, here = {}, place()
		--: is(all, List(things.Item))
		all[1] = { key = "start", text = "What you opened", press = function() go(places.start) end, off = here.at == "", keys = { "alt+home" } }
		all[2] = { key = "up", text = "To what it's in", press = function()
			local names = crumbs()
			for i = #names - 1, 1, -1 do
				local to = names[i]
				local where = to and to.place
				if where then return go(where) end
			end
			go(places.start)
		end, off = here.at == "", keys = { "alt+up" } }
		all[3] = { key = "again", text = "Look again", press = function() load(true) end, keys = { "f5", "ctrl+r" } }
		all[4] = { key = "window", text = "New window", press = function() program.open_window(here) end, keys = { "ctrl+n" }, line = true }
		all[5] = { key = "close", text = "Close window", press = o.close, keys = { "ctrl+w" } }
		return all
	end
	--: is_function(menu, {}, { List(things.Item) })

	local function sorting(list)
		--: is(list, listed.Listed)
		local type_, shown = columns.type_name(list.kind) or "", list.columns()
		local texts = { "As it was told" } --: is(texts, List(String))
		for _, one in ipairs(shown) do texts[#texts + 1] = one.label end
		local by = order_of(type_) or ""
		local all = {} --: is(all, List(things.Item))
		for i, text in ipairs(texts) do
			local value = i == 1 and "" or text
			all[i] = { key = text, text = text, checked = value == by and "true" or "false", press = function()
				program.set_order(type_, value)
				list.sort()
				tell()
			end }
		end
		return { kind = "button", key = "sorted", text = "Sorted by: " .. (by == "" and "as it was told" or by), menu = function() return all end }
	end
	--: is_function(sorting, { listed.Listed }, { Thing })

	local function page()
		noted:read("page")
		local names, way = crumbs(), {}
		--: is(way, List(Thing))
		if place().at ~= "" then way[1] = { kind = "button", key = "start", look = look.sheet.crumb, text = START, press = function() go(places.start) end } end
		for i = 1, #names - 1 do
			local one = names[i]
			local to = one and one.place
			if one then
				way[#way + 1] = { kind = "text", key = "between" .. i, look = rule("between"), text = "›" }
				way[#way + 1] = to and { kind = "button", key = "crumb" .. i, look = look.sheet.crumb, text = one.text, press = function() go(to) end } or { kind = "text", key = "crumb" .. i, text = one.text }
			end
		end
		-- What went well stands where there is room for it anyway: nothing has to move for it.
		local heading, last_doing = { { kind = "heading", key = "here", look = rule("here"), text = title() } }, doings[#doings] --: is(heading, List(Thing))
		local is_beside = last_doing ~= nil and last_doing.state == "done"
		if last_doing and is_beside then heading[2] = doing_of(last_doing, true) end
		local top = { { kind = "group", key = "bar", look = look.sheet.bar, children = {
			{ kind = "group", key = "steps", look = look.sheet.steps, children = {
				{ kind = "button", key = "back", text = "Back", off = at <= 1, press = function() move(-1) end, keys = { "alt+left" } },
				{ kind = "button", key = "forward", text = "Forward", off = at >= #stack, press = function() move(1) end, keys = { "alt+right" } },
				{ kind = "button", key = "more", text = "Window", menu = menu },
			} },
			{ kind = "group", key = "way", look = look.sheet.way, children = way },
		} }, { kind = "group", key = "heading", look = look.sheet.headline, children = heading } } --: is(top, List(Thing))
		local out, own, only = {}, now, nil
		--: is(out, List(Thing)); is(only, Optional(listed.Listed))
		if own and not place().name then
			local type_ = columns.type_name(own.kind)
			local target = type_ and target_of(type_, own.value, title())
			if target then buttons(top, target, "actions") end
		end
		for _, one in ipairs(doings) do if not (is_beside and one == last_doing) then top[#top + 1] = doing_of(one, false) end end
		if own then
			if place().at ~= "" then add_value(out, own.kind, own.value, NONE, title(), 0) end
			local shown = {} --: is(shown, List(String))
			for path in pairs(lists) do shown[#shown + 1] = path end
			for _, path in ipairs(told_lists) do
				if troubles[path] then out[#out + 1] = { kind = "text", key = "trouble " .. path, look = rule("trouble"), text = words.label(path:sub(2)) .. ": " .. (troubles[path] or ""), live = "alert" } end
			end
			local first = shown[1]
			-- A list that is all there is fills the window. What else there is to say stands above it.
			local simple = 0
			for _, one in ipairs(out) do if one.look == look.sheet.field_line or one.look == look.sheet.trouble then simple = simple + 1 end end
			local list = first and lists[first]
			if first and list and #shown == 1 and list.count() > 0 and (first == "opened" or first == "" or first:sub(1, 1) == "~" and simple == #out and simple < 6) then
				only = list
				if first == "" then
					out = {}
					add_losses(out, list.losses())
				end
			else
				for _, path in ipairs(told_lists) do
					local one = lists[path]
					if one then
						local inner = #told_lists > 1 and { { kind = "heading", key = "name", look = look.sheet.name, text = one.name } } or {} --: is(inner, List(Thing))
						add_list(inner, path, one)
						out[#out + 1] = { kind = "group", key = path, look = look.sheet.part, children = inner }
					elseif not troubles[path] then out[#out + 1] = { kind = "text", key = path, look = rule("note"), text = "Looking…" } end
				end
				if place().at == "" then
					out[#out + 1] = { kind = "text", key = "nothing", look = rule("note"), text = "Nothing is open yet. What you open stays on this page." }
				end
			end
		elseif trouble then
			out[1] = { kind = "text", key = "trouble", look = rule("trouble"), text = trouble or "", live = "alert" }
			out[2] = { kind = "group", key = "actions", look = look.sheet.actions, children = { { kind = "button", key = "again", text = "Look again", press = function() load(true) end } } }
		else out[1] = { kind = "text", key = "looking", look = rule("note"), text = "Looking…" } end
		local result = { title = title(), look = look.sheet, top = top, main = { kind = "group", key = "all", look = look.sheet.main, children = out }, menu = menu, dialogs = dialogs() } --: is(result, things.Page)
		if only then
			for _, one in ipairs(out) do top[#top + 1] = one end
			top[#top + 1] = { kind = "group", key = "sorting", look = look.sheet.actions, children = { sorting(only), { kind = "text", key = "count", look = rule("note"), text = ("%d in it"):format(only.count()) } } }
			top[#top + 1] = head_of(only)
			result.main = only.table("list", at, menu_of(only))
		end
		return result
	end
	--: is_function(page, {}, { things.Page })

	load(false)
	return { page = page, kept = kept, go = go, title = title,
		refresh = function(root)
			local here = place().at
			if root == "" or here == "" or root_of(here) == "" or here:sub(1, #root) == root then load(true) end
		end,
		known = function()
			local all, own = {}, now
			--: is(all, List(forms.Known))
			local function add(type_, value, text)
				--: is(type_, String)
				--: is(value, Json)
				--: is(text, String)
				local target = target_of(type_, value, text)
				if target then all[#all + 1] = { at = places.of(target.at).at, text = text, type = target.type } end
			end
			local type_ = own and columns.type_name(own.kind)
			if own and type_ and place().at ~= "" then add(type_, own.value, title()) end
			for _, list in pairs(lists) do
				local of = columns.type_name(list.kind)
				if of and of ~= ON_START then for _, item in ipairs(list.items()) do add(of, item, (short(list.kind, item) or "?") .. " — in " .. title()) end end
			end
			return all
		end,
		out = function()
			local all, fields = {}, { at = at, kept = kept_json.write(kept:out()) }
			--: is(all, List(Json)); is(fields, Map(String, Json))
			for i, one in ipairs(stack) do all[i] = places.write(one) end
			fields.places = { is = "list", items = all }
			local one = asked
			if one then
				local answers = {} --: is(answers, Map(String, Json))
				for key, answer in pairs(one.answers) do answers[key] = answer end
				fields.form = { is = "object", fields = { at = one.target.at, type = one.target.type, text = one.target.text, name = one.can.name, answers = { is = "object", fields = answers } } }
			end
			return { is = "object", fields = fields }
		end,
		closed = function()
			is_closed = true
			stop_all()
		end }
end
--: is_function(M.new, { Options }, { Window })

M.ON_START = ON_START
M.TYPES = { [ON_START] = { is = "record", fields = { { name = "name", kind = { is = "text", holds = "nothing private" } }, { name = "what", kind = { is = "text", holds = "nothing private" } } }, functions = {}, key = nil, counts_as = {} } }
--: is(M.TYPES, described.Types)

return M
