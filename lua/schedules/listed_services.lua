-- listed_services({ tools, sources, none }) -> the schedules.service_rows Listing of the services of several init systems in one list.
--   sources: each { scope, source }: scope: "system" or "user", which the rows say; source: a schedules.service_sources Source. Two with the same scope are one init system each, and a name is taken once
--   none: what listing fails with where there is no source, for people
--
-- A source that can't be listed is a loss of the list, and the others are shown; if none can, listing fails with the reason of the first.
-- It follows the sources only while it's followed itself.
local property = require("finding.property")
local results = require("results")
local rows = require("schedules.service_rows")
local schedules = require("schedules.service")
local sources = require("schedules.service_sources")

--: Scoped = {
--:   scope = String,
--:   source = sources.Source,
--: }
--: Options = {
--:   tools = results.Tools,
--:   sources = List(Scoped),
--:   none = String,
--: }
-- from: which of the sources has it
--: Known = {
--:   from = Number,
--:   row = rows.Row,
--: }

-- How many rows are told or listed at once, as each is written for who follows from afar.
local PART = 32
-- What a row says for each phase of schedules.service.
local STATES = { running = "running", starting = "starting", ending = "stopping", stopped = "stopped", failed = "failed", ["waits to try again"] = "restarting" }
--: is(STATES, Map(schedules.Phase, String))
local STARTS = { stopped = true, failed = true } --: is(STARTS, Set(String))
local STOPS = { running = true, starting = true, ["waits to try again"] = true } --: is(STOPS, Set(String))

-- A key is part of an address, so it has letters, digits, "." and "-" as they are, and every other byte as "_" and two digits.
local function key_of(scope, name)
	--: is(scope, String); is(name, String)
	return scope .. "." .. name:gsub("[^%w.-]", function(one) return ("_%02x"):format(one:byte() or 0) end)
end
--: is_function(key_of, { String, String }, { String })

local function text(name, value)
	--: is(name, String); is(value, String)
	local own = { is = "text", name = name, text = value } --: is(own, property.Text)
	return own
end
--: is_function(text, { String, String }, { property.Text })

local function row_of(scope, seen)
	--: is(scope, String); is(seen, sources.Seen)
	local service, phase, starts = seen.service, seen.phase, seen.starts
	local all = { text(property.names.title, service.name), text("scope", scope) } --: is(all, List(property.Property))
	local about, since = service.about, seen.since_unix_seconds
	if about then all[#all + 1] = text(property.names.note, about) end
	if phase then all[#all + 1] = text("state", STATES[phase] or phase) end
	if starts ~= nil then all[#all + 1] = { is = "yes or no", name = "starts_with_computer", is_so = starts } end
	if since and phase == "running" then all[#all + 1] = { is = "time", name = "running_since", unix_seconds = since } end
	local at_start = service.at_start
	local function choose(whether)
		--: is(whether, Boolean)
		if not at_start or starts ~= not whether then return nil end
		return function(told)
			--: is(told, results.Told(results.Nothing))
			return at_start.change(whether, told)
		end
	end
	--: is_function(choose, { Boolean }, { Optional(Function({ results.Told(results.Nothing) }, { results.Running })) })
	-- What the init system or its tool refuses is said in its words, after what was tried on which service.
	local function say(verb, act)
		--: is(verb, String); is(act, Optional(Function({ results.Told(results.Nothing) }, { results.Running })))
		if not act then return nil end
		return function(told)
			--: is(told, results.Told(results.Nothing))
			return act(function(result)
				if result.is == "failed" then return told(results.failed("Can't " .. verb .. " “" .. service.name .. "”: " .. result.why)) end
				told(result)
			end)
		end
	end
	--: is_function(say, { String, Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }, { Optional(Function({ results.Told(results.Nothing) }, { results.Running })) })
	-- Of one whose state nobody says, nothing is known that would rule anything out.
	local row = { key = key_of(scope, service.name), name = service.name, properties = all,
		start_service = say("start", (not phase or STARTS[phase]) and service.start or nil),
		stop_service = say("stop", (not phase or STOPS[phase]) and service.stop or nil),
		restart_service = say("restart", (not phase or phase == "running") and service.restart or nil),
		enable_service = say("enable", choose(true)), disable_service = say("disable", choose(false)) }
	--: is(row, rows.Row)
	return row
end
--: is_function(row_of, { String, sources.Seen }, { rows.Row })

return function(options)
	--: is(options, Options)
	local tools, all = options.tools, options.sources
	local known = {} --: is(known, Map(String, Known))
	local is_listed = false
	local followers = {} --: is(followers, List(results.Follower(rows.Changes)))
	local stops = {} --: is(stops, List(Function({}, {})))

	-- Every source's services, as rows; and of the sources that couldn't be listed, why.
	local function look(done)
		--: is(done, Function({ List(rows.Row), List(results.Loss) }, { }))
		local found, losses, left = {}, {}, #all --: is(found, List(rows.Row)); is(losses, List(results.Loss))
		local runs = {} --: is(runs, List(results.Running))
		local new = {} --: is(new, Map(String, Known))
		local function finish()
			known, is_listed = new, true
			done(found, losses)
		end
		--: is_function(finish, {}, {})
		if left == 0 then tools.wake(finish, tools.now_ms()) end
		for i, one in ipairs(all) do
			runs[i] = one.source.list(function(listed)
				if listed.is == "done" then
					for _, seen in ipairs(listed.value) do
						local row = row_of(one.scope, seen)
						if not new[row.key] then
							local now = { from = i, row = row } --: is(now, Known)
							new[row.key] = now
							found[#found + 1] = row
						end
					end
				else losses[#losses + 1] = { what = one.scope .. " services", content = nil, why = results.why(listed), since_unix_seconds = nil } end
				left = left - 1
				if left == 0 then finish() end
			end)
		end
		return { stop = function() for _, run in ipairs(runs) do run.stop() end end }
	end
	--: is_function(look, { Function({ List(rows.Row), List(results.Loss) }, {}) }, { results.Running })

	local function tell(changes)
		--: is(changes, rows.Changes)
		for _, follower in ipairs({ unpack(followers) }) do follower.heard(changes) end
	end
	--: is_function(tell, { rows.Changes }, {})

	local function begin()
		for i, one in ipairs(all) do
			local follow = one.source.follow
			if follow then
				stops[#stops + 1] = follow({ started = function(gap)
					if not gap.can_have_missed_some then return end
					for _, follower in ipairs({ unpack(followers) }) do
						follower.interrupted("the " .. one.scope .. " services changed as a whole")
						follower.started({ can_have_missed_some = true })
					end
				end, interrupted = function() end, heard = function(seens)
					local changes = { rows = {}, gone = {} } --: is(changes, rows.Changes)
					for _, seen in ipairs(seens.seen) do
						local row = row_of(one.scope, seen)
						local before = known[row.key]
						if not before or before.from == i then
							local now = { from = i, row = row } --: is(now, Known)
							known[row.key] = now
							changes.rows[#changes.rows + 1] = row
						end
					end
					for _, name in ipairs(seens.gone) do
						local key = key_of(one.scope, name)
						local before = known[key]
						if before and before.from == i then
							known[key] = nil
							changes.gone[#changes.gone + 1] = key
						end
					end
					if #changes.rows > 0 or #changes.gone > 0 then tell(changes) end
				end }).stop
			end
		end
	end
	--: is_function(begin, {}, {})

	local own = { list = function(told)
		--: is(told, results.Told(results.Part(rows.Row)))
		local is_over = false
		local running = look(function(found, losses)
			if is_over then return end
			is_over = true
			if #all == 0 then return told(results.failed(options.none)) end
			local first = losses[1]
			if first and #losses == #all then return told(results.failed("Can't list services: " .. first.why .. ".")) end
			local function part(from)
				--: is(from, Number)
				local items = {} --: is(items, List(rows.Row))
				for i = from, math.min(from + PART - 1, #found) do items[#items + 1] = found[i] end
				local more = nil --: is(more, Optional(Function({ results.Told(results.Part(rows.Row)) }, { results.Running })))
				if from + PART <= #found then more = function(hear) return results.later(tools, hear, part(from + PART)) end end
				return results.part(items, more, from == 1 and losses or {})
			end
			--: is_function(part, { Number }, { results.Done(results.Part(rows.Row)) })
			told(part(1))
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			running.stop()
			told({ is = "stopped" })
		end }
	end, find_one = function(key, told)
		--: is(key, String)
		--: is(told, results.Told(Optional(rows.Row)))
		local function answer()
			local one = known[key]
			return results.done(one and one.row or nil)
		end
		--: is_function(answer, {}, { results.Done(Optional(rows.Row)) })
		if is_listed then return results.later(tools, told, answer()) end
		local is_over = false
		local running = look(function()
			if is_over then return end
			is_over = true
			told(answer())
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			running.stop()
			told({ is = "stopped" })
		end }
	end, follow_changes = function(follower)
		--: is(follower, results.Follower(rows.Changes))
		followers[#followers + 1] = follower
		follower.started({ can_have_missed_some = false })
		if #followers == 1 then begin() end
		return { stop = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			if #followers > 0 then return end
			for _, stop in ipairs(stops) do stop() end
			stops = {}
		end }
	end }
	--: is(own, rows.Listing)
	return own
end
