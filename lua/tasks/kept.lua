-- Tasks made of cards (lua/cards/card.lua), each one iCalendar (RFC 5545) with a VTODO.
--
--   kept.task_list({ tools, cards, format, zones_of, here, name, poll_ms }) -> a task.TaskList. As calendars.kept's
--
-- What is part of what, a RELATED-TO says in the part. A part of something that isn't there is told as if it were none.
local card = require("cards.card")
local content_lines = require("net.content_lines")
local days = require("times.days")
local fields = require("cards.fields")
local hash = require("web.hash")
local repeats = require("times.repeats")
local results = require("results")
local rules = require("times.rules")
local schema = require("net.schema")
local tasks = require("tasks.task")
local zones = require("times.zones")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, cards = card.Cards, format = content_lines.Format, zones_of = fields.ZonesOf, here = zones.Zone, name = String, poll_ms = Number }
--: local Component = schema.Fields
--: local Running = results.Running
--: local Task = tasks.Task
--: Read = { card = card.Card, whole = Component, own = Component, uid = String, part_of = String, moments = Function({ fields.Property }, { List(fields.Moment) }) }

local FAR = 100 * 366 * 86400

function M.task_list(options)
	--: is(options, Options)
	local tools, cards, format, here = options.tools, options.cards, options.format, options.here

	local function read(own)
		--: is(own, card.Card)
		local whole = schema.fields(content_lines.parse(format, own.text)[1])
		local todo = whole and fields.inner(whole, "VTODO")[1]
		if not whole or not todo then return nil end
		local part_of = ""
		for _, one in ipairs(fields.all(todo, "RELATED-TO")) do
			local kind = fields.parameter(one, "RELTYPE"):upper()
			if kind == "" or kind == "PARENT" then part_of = fields.plain(one.value) end
		end
		return { card = own, whole = whole, own = todo, uid = fields.text(todo, "UID"), part_of = part_of, moments = fields.moments(options.zones_of, whole) }
	end
	--: is_function(read, { card.Card }, { Optional(Read) })

	local function stamp(own)
		--: is(own, Component)
		local now = fields.written(math.floor(tools.unix_time()), false) .. "Z"
		fields.put(own, "DTSTAMP", fields.property(now, nil))
		fields.put(own, "LAST-MODIFIED", fields.property(now, nil))
		fields.put(own, "SEQUENCE", fields.property((tonumber(fields.text(own, "SEQUENCE")) or -1) + 1, nil))
	end
	local function set_due(whole, own, due)
		--: is(whole, Component)
		--: is(own, Component)
		--: is(due, tasks.Due)
		local moment
		if due.is == "day" then
			if not days.is_real(due.day) then return "there is no such day" end
			moment = { clock = days.number(due.day) * 86400, is_day = true, zone = nil } --: is(moment, fields.Moment)
		else
			local name = due.zone_name
			local zone = name and options.zones_of(name) or not name and zones.utc or nil
			if not zone then return "there is no zone called " .. (name or "") end
			moment = { clock = zones.clock(zone, math.floor(due.unix_seconds)), is_day = false, zone = zone }
			local all, described = fields.inner(whole, "VTIMEZONE"), zone.name ~= "UTC" and fields.zone(zone) or nil
			for _, one in ipairs(all) do if fields.text(one, "TZID") == zone.name then described = nil end end
			if described then
				all[#all + 1] = described
				fields.put_inner(whole, "VTIMEZONE", all)
			end
		end
		fields.put(own, "DUE", fields.moment(moment))
		fields.put(own, "DURATION", nil)
		-- It has to be of the same kind as when it's due, and before it.
		fields.put(own, "DTSTART", nil)
		return nil
	end
	--: is_function(set_due, { Component, Component, tasks.Due }, { Optional(String) })
	local function apply(whole, own, changes)
		--: is(whole, Component)
		--: is(own, Component)
		--: is(changes, tasks.TaskChanges)
		local title, notes, due, priority, labels = changes.title, changes.notes, changes.due, changes.priority, changes.labels
		if title then fields.put_text(own, "SUMMARY", title) end
		if notes then fields.put_text(own, "DESCRIPTION", notes) end
		if labels then fields.put(own, "CATEGORIES", #labels > 0 and fields.property(fields.list(labels), nil) or nil) end
		if changes.is_without_priority then fields.put(own, "PRIORITY", nil) end
		-- RFC 5545, section 3.8.1.9: 1 to 4, 5, and 6 to 9.
		if priority then fields.put(own, "PRIORITY", fields.property(priority == "high" and 1 or priority == "normal" and 5 or 9, nil)) end
		if changes.is_without_due then
			if fields.first(own, "RRULE") then return "it comes back, so it needs a time" end
			fields.put(own, "DUE", nil)
		end
		if due then return set_due(whole, own, due) end
		return nil
	end
	--: is_function(apply, { Component, Component, tasks.TaskChanges }, { Optional(String) })
	local function set_done(own, is_done)
		--: is(own, Component)
		--: is(is_done, Boolean)
		fields.put(own, "STATUS", fields.property(is_done and "COMPLETED" or "NEEDS-ACTION", nil))
		fields.put(own, "COMPLETED", is_done and fields.property(fields.written(math.floor(tools.unix_time()), false) .. "Z", nil) or nil)
		fields.put(own, "PERCENT-COMPLETE", is_done and fields.property(100, nil) or nil)
	end
	-- On to when it comes back; false if it doesn't any more.
	local function go_on(found, own)
		--: is(found, Read)
		--: is(own, Component)
		local rule_property, due, start = fields.first(own, "RRULE"), fields.first(own, "DUE"), fields.first(own, "DTSTART")
		local base = start or due
		local first = base and found.moments(base)[1]
		if not rule_property or not first then return false end
		local rule = rules.read(fields.words(rule_property), function(text)
			local clock, _, is_utc = fields.clock_of(text)
			return clock and is_utc and not first.is_day and zones.clock(first.zone or here, clock) or clock
		end)
		local times = rule and rule.times
		if not rule or times and times <= 1 then return false end
		rule.times = nil
		local at = repeats.clocks(rule, first.clock, first.clock + 1, first.clock + FAR)[1]
		if not at then return false end
		for _, name in ipairs({ "DUE", "DTSTART" }) do
			local property = fields.first(own, name)
			local moment = property and found.moments(property)[1]
			if moment then fields.put(own, name, fields.moment({ clock = moment.clock + at - first.clock, is_day = moment.is_day, zone = moment.zone })) end
		end
		if times then
			local words = fields.words(rule_property)
			words.COUNT = ("%d"):format(times - 1)
			fields.put(own, "RRULE", fields.rule(words))
		end
		return true
	end
	--: is_function(go_on, { Read, Component }, { Boolean })
	local function text_of(whole)
		--: is(whole, Component)
		return content_lines.write(format, { is = "object", fields = whole }, "VCALENDAR")
	end
	--: is_function(text_of, { Component }, { String })
	local function no(told, why)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(why, String)
		local trouble = results.failed(why)
		tools.wake(function() told(trouble) end, tools.now_ms())
		return { stop = function() end }
	end
	--: is_function(no, { Function({ results.Trouble }, {}), String }, { Running })

	local make, add
	local cards_add = cards.add
	-- parts: by the uid of what they are part of.
	make = function(found, parts, depth)
		--: is(found, Read)
		--: is(parts, Map(String, List(Read)))
		--: is(depth, Number)
		local own, whole, replace, remove = found.own, found.whole, found.card.replace, found.card.remove
		local inner = {}
		--: is(inner, List(Task))
		-- Somebody could have written a circle.
		if depth < 20 then for i, one in ipairs(parts[found.uid] or {}) do inner[i] = make(one, parts, depth + 1) end end
		local function edited(edit, told)
			--: is(edit, Function({ Component, Component }, { Optional(String) }))
			--: is(told, results.Told(Task))
			if not replace then return no(told, "it can only be read") end
			local new_whole = fields.copy(whole)
			local new = fields.inner(new_whole, "VTODO")[1] or {}
			local why = edit(new_whole, new)
			if why then return no(told, why) end
			stamp(new)
			return replace(text_of(new_whole), function(result)
				if result.is ~= "done" then return told(result) end
				local now = read(result.value)
				if now then told(results.done(make(now, parts, depth))) else told({ is = "unclear", why = "it was written, but can't be understood" }) end
			end)
		end
		--: is_function(edited, { Function({ Component, Component }, { Optional(String) }), results.Told(Task) }, { Running })
		local said, due = fields.first(own, "DUE"), nil
		--: is(due, Optional(tasks.Due))
		local moment = said and found.moments(said)[1]
		if moment then
			local zone = moment.zone
			if moment.is_day then due = { is = "day", day = days.from_number(moment.clock / 86400) }
			else due = { is = "time", unix_seconds = zones.unix_seconds(zone or here, moment.clock), zone_name = zone and zone.name } end
		end
		local priority, done_at = tonumber(fields.text(own, "PRIORITY")) or 0, fields.first(own, "COMPLETED")
		local done_moment = done_at and found.moments(done_at)[1]
		return { key = found.card.key, title = fields.text(own, "SUMMARY"), notes = fields.text(own, "DESCRIPTION"), due = due, priority = priority >= 1 and priority <= 4 and "high" or priority == 5 and "normal" or priority >= 6 and priority <= 9 and "low" or nil,
			labels = fields.texts(own, "CATEGORIES"), is_done = fields.text(own, "STATUS"):upper() == "COMPLETED", done_at_unix_seconds = done_moment and fields.unix_seconds(done_moment, here) or nil,
			comes_back = fields.first(own, "RRULE") ~= nil, parts = inner,
			finish = replace and function(told) return edited(function(_, new)
				if not go_on(found, new) then set_done(new, true) end
				return nil
			end, told) end or nil,
			reopen = replace and function(told) return edited(function(_, new)
				set_done(new, false)
				return nil
			end, told) end or nil,
			change = replace and function(changes, told) return edited(function(new_whole, new) return apply(new_whole, new, changes) end, told) end or nil,
			add_part = cards_add and function(task, told) return add(task, found.uid, told) end or nil,
			remove = remove and function(told)
				local steps, all = results.steps(), {}
				--: is(all, List(Task))
				for i, one in ipairs(inner) do all[i] = one end
				local function remove_next(result)
					--: is(result, results.Result(results.Nothing))
					if result.is ~= "done" then return told(result) end
					local part = table.remove(all)
					local remove_part = part and part.remove
					steps.now(remove_part and remove_part(remove_next) or remove(told))
				end
				--: is(remove_next, results.Told(results.Nothing))
				remove_next(results.nothing)
				return steps.running
			end or nil }
	end
	--: is_function(make, { Read, Map(String, List(Read)), Number }, { Task })

	add = function(task, part_of, told)
		--: is(task, tasks.NewTask)
		--: is(part_of, String)
		--: is(told, results.Told(Task))
		if not cards_add then return no(told, "it can only be read") end
		local own, whole, uid, comes_back = {}, {}, hash.hex(tools.random(16)), task.comes_back_after
		--: is(own, Component); is(whole, Component)
		fields.put(whole, "VERSION", fields.property("2.0", nil))
		fields.put(whole, "PRODID", fields.property("-//everything//tasks//EN", nil))
		fields.put(own, "UID", fields.property(uid, nil))
		stamp(own)
		fields.put(own, "CREATED", fields.first(own, "DTSTAMP"))
		fields.put(own, "STATUS", fields.property("NEEDS-ACTION", nil))
		local why = apply(whole, own, { title = task.title, notes = task.notes, due = task.due, priority = task.priority, labels = task.labels })
		if why then return no(told, why) end
		if comes_back then
			local due = fields.first(own, "DUE")
			if not due then return no(told, "it comes back, so it needs a time") end
			if comes_back.every < 1 or comes_back.every % 1 ~= 0 then return no(told, "it can't come back after " .. comes_back.every) end
			fields.put(own, "RRULE", fields.rule(rules.write(repeats.simple(comes_back.unit, comes_back.every), function() return "" end)))
			-- What repeats needs it (RFC 5545, section 3.8.2.4).
			fields.put(own, "DTSTART", due)
			fields.put(own, "DUE", due)
		end
		if part_of ~= "" then fields.put(own, "RELATED-TO", fields.property(part_of, nil)) end
		fields.put_inner(whole, "VTODO", { own })
		return cards_add({ uid = uid, text = text_of(whole) }, function(result)
			if result.is ~= "done" then return told(result) end
			local found = read(result.value)
			if found then told(results.done(make(found, {}, 0))) else told({ is = "unclear", why = "it was written, but can't be understood" }) end
		end)
	end
	--: is_function(add, { tasks.NewTask, String, results.Told(Task) }, { Running })

	local function look(told) return cards.list({ component = "VTODO", from_unix_seconds = nil, before_unix_seconds = nil }, told) end
	--: is_function(look, { results.Told(List(card.Card)) }, { Running })
	-- What is part of these, and of those, by the uid of what they are part of.
	local function put_parts(parts, all)
		--: is(parts, Map(String, List(Read))); is(all, List(Read))
		for _, one in ipairs(all) do
			if one.part_of == one.uid then continue end
			local list = parts[one.part_of] or {}
			parts[one.part_of] = list
			list[#list + 1] = one
		end
	end
	local function read_all(listed)
		--: is(listed, List(card.Card))
		local all, losses = {}, {}
		--: is(all, List(Read)); is(losses, List(results.Loss))
		for _, one in ipairs(listed) do
			local found = read(one)
			if found then all[#all + 1] = found else losses[#losses + 1] = { what = one.key, why = "it isn't a task" } end
		end
		return all, losses
	end
	--: is_function(read_all, { List(card.Card) }, { List(Read), List(results.Loss) })
	local function find_one(key, told)
		--: is(key, String); is(told, results.Told(Optional(Task)))
		local steps, parts, list_parts = results.steps(), {}, cards.list_parts
		--: is(parts, Map(String, List(Read)))
		steps.now(cards.find_one(key, function(got)
			if got.is ~= "done" then return told(got) end
			local there = got.value
			if not there then return told(results.done(nil)) end
			local found = read(there)
			if not found then return told(results.failed("it isn't a task")) end
			local outer = found
			if not list_parts then
				return steps.now(look(function(listed)
					if listed.is ~= "done" then return told(listed) end
					put_parts(parts, (read_all(listed.value)))
					told(results.done(make(outer, parts, 0)))
				end))
			end
			local ask, left, seen = list_parts, { outer.uid }, { [outer.uid] = true }
			--: is(left, List(String)); is(seen, Set(String))
			local function go_on()
				local uid = table.remove(left)
				if not uid then return told(results.done(make(outer, parts, 0))) end
				steps.now(ask(uid, function(listed)
					if listed.is ~= "done" then return told(listed) end
					local own = {}
					--: is(own, List(Read))
					for _, one in ipairs((read_all(listed.value))) do
						if one.part_of == uid and not seen[one.uid] then
							own[#own + 1], left[#left + 1], seen[one.uid] = one, one.uid, true
						end
					end
					put_parts(parts, own)
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
		return steps.running
	end
	--: is_function(find_one, { String, results.Told(Optional(Task)) }, { Running })
	local list = { name = options.name, find_one = find_one, list_tasks = function(told)
		return look(function(listed)
			if listed.is ~= "done" then return told(listed) end
			local there, parts, outer = {}, {}, {}
			--: is(there, Set(String)); is(parts, Map(String, List(Read))); is(outer, List(Task))
			local all, losses = read_all(listed.value)
			for _, one in ipairs(all) do there[one.uid] = true end
			put_parts(parts, all)
			for _, one in ipairs(all) do if not there[one.part_of] or one.part_of == one.uid then outer[#outer + 1] = make(one, parts, 0) end end
			told(results.with_losses(outer, losses))
		end)
	end, add_task = cards_add and function(task, told) return add(task, "", told) end or nil, follow_changes = function(follower)
		return card.followed(tools, options.poll_ms, cards, { started = follower.started, interrupted = follower.interrupted, heard = function(changed)
			local found = read(changed.card)
			local task = found and make(found, {}, 0)
			if not task then return end
			if changed.is == "added" then follower.heard({ is = "added", task = task }) elseif changed.is == "changed" then follower.heard({ is = "changed", task = task }) else follower.heard({ is = "removed", task = task }) end
		end })
	end, remove_with_all_tasks = cards.remove_all } --: is(list, tasks.TaskList)
	-- What it's a part of or what its parts are makes no difference to whether it's found.
	tasks.sources[list] = card.source({ tools = tools, poll_ms = options.poll_ms, cards = cards, make = function(own)
		local found = read(own)
		return found and make(found, {}, 0)
	end, find_one = find_one, properties_of = function(task) return tasks.properties_of(task, function(clock) return zones.unix_seconds(options.here, clock) end) end })
	return list
end
--: is_function(M.task_list, { Options }, { tasks.TaskList })

return M
