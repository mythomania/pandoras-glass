-- The conversation with one virtual machine of QEMU, by QMP (docs/interop/qmp-spec.rst in QEMU's source).
--
--   qmp(tools, reach) -> a Conversation. reach: to its socket, as linux.socket_files makes it. QEMU talks to one at a time on a socket and lets others wait, so all that is to use a machine
--     share one Conversation. It's opened once something is asked
--   ask(steps, command, arguments, is_change, fail, next): next(what it returned), or fail(Trouble)
--   follow(heard, lost) -> stop: heard(event, data) for each, such as "SHUTDOWN"; lost(why): nothing is heard any more, until somebody asks again
--   number() -> which conversation this is: another number after it was lost. The machine at that socket can be another one then
--   close()
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

--: local Fields = schema.Fields
--: Waiting = { answered = Function({ Optional(json.Json), Optional(String) }, {}), lost = Function({ String }, {}) }
--: Following = { heard = Function({ String, Fields }, {}), lost = Function({ String }, {}) }
--: Conversation = { ask = Function({ results.OperationSequence, String, Fields, Boolean, Function({ results.ErrorResult }, {}), Function({ json.Json }, {}) }, {}), follow = Function({ Function({ String, Fields }, {}), Function({ String }, {}) }, { Function({}, {}) }), number = Function({}, { Number }), close = Function({}, {}) }

local PATIENCE_MS = 10000

return function(tools, reach)
	--: is(tools, results.EventLoop)
	--: is(reach, streams.Connector)
	local link, is_open, is_opening, count, last = nil, false, false, 0, 0
	--: is(link, Optional(streams.Link))
	local waiting, queue, following = {}, {}, {}
	--: is(waiting, Map(String, Waiting)); is(queue, List(String)); is(following, Map(Number, Following))
	local cancel = function() end
	local expire = function() end
	local function lose(why)
		--: is(why, String)
		--: returns()
		local own, all = link, waiting
		link, is_open, is_opening, waiting, queue = nil, false, false, {}, {}
		tools.schedule(expire, nil)
		cancel()
		if own then own:close() end
		for _, one in pairs(all) do one.lost(why) end
		local hearing = {} --: is(hearing, List(Following))
		for _, one in pairs(following) do hearing[#hearing + 1] = one end
		for _, one in ipairs(hearing) do one.lost(why) end
	end
	expire = function() lose("it doesn't answer") end

	local function take(line)
		--: is(line, String)
		--: returns()
		local fields = schema.fields_from_json((json.parse(line)))
		if not fields then return lose("this isn't QMP") end
		if fields.QMP then
			local own = link
			if own then own:send('{"execute":"qmp_capabilities","id":"begin"}\n') end
			return
		end
		local event, id = schema.text_from_json(fields.event), schema.text_from_json(fields.id)
		if event then
			local data, hearing = schema.fields_from_json(fields.data) or {}, {}
			--: is(hearing, List(Following))
			for _, one in pairs(following) do hearing[#hearing + 1] = one end
			for _, one in ipairs(hearing) do one.heard(event, data) end
			return
		end
		if id == "begin" then
			is_open, is_opening = true, false
			tools.schedule(expire, nil)
			local own, all = link, queue
			queue = {}
			for _, one in ipairs(all) do if own then own:send(one) end end
			return
		end
		local one = waiting[id or ""]
		if not id or not one then return end
		waiting[id] = nil
		local trouble = schema.fields_from_json(fields.error)
		if trouble then one.answered(nil, schema.text_from_json(trouble.desc) or "it refuses") else one.answered(fields["return"], nil) end
	end

	local function open()
		if is_open or is_opening then return end
		is_opening, count = true, count + 1
		tools.schedule(expire, tools.now_ms() + PATIENCE_MS)
		cancel = reach.open(function(stream, why)
			if not stream then return lose(why or "it can't be reached") end
			local rest = ""
			link = streams.create_link(stream, { on_data = function(data)
				rest = rest .. data
				while true do
					local line, after = rest:match("^([^\n]*)\n(.*)$")
					if not line or not after then return end
					rest = after
					if line:find("%S") then take(line) end
				end
			end, on_ended = function(own) lose(own) end, on_bytes_sent = nil })
		end)
	end

	return { ask = function(steps, command, arguments, is_change, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(command, String)
		--: is(arguments, Fields)
		--: is(is_change, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ json.Json }, {}))
		last = last + 1
		local id, is_over = ("%d"):format(last), false
		local give_up = function() end
		local function finish()
			is_over = true
			waiting[id] = nil
			tools.schedule(give_up, nil)
		end
		local function lost(why)
			--: is(why, String)
			--: returns()
			if is_over then return end
			finish()
			if is_change then fail({ discriminator = "unclear", error_message = why }) else fail({ discriminator = "not now", error_message = why, retry_after_ms = nil }) end
		end
		give_up = function() lost("it doesn't answer") end
		waiting[id] = { lost = lost, answered = function(value, why)
			if is_over then return end
			finish()
			if value == nil then return fail(results.failed(why or "it told nothing")) end
			next_(value)
		end }
		tools.schedule(give_up, tools.now_ms() + PATIENCE_MS)
		local line = json.serialize({ discriminator = "object", fields = { execute = command, arguments = { discriminator = "object", fields = arguments }, id = id } }) .. "\n"
		local own = link
		open()
		if is_open and own then own:send(line) else queue[#queue + 1] = line end
		steps.set_current_operation({ cancel = function()
			if is_over then return end
			finish()
			if is_change then fail({ discriminator = "unclear", error_message = "it was stopped on the way" }) else fail({ discriminator = "stopped" }) end
		end })
	end, follow = function(heard, lost)
		last = last + 1
		local own = last
		following[own] = { heard = heard, lost = lost }
		return function() following[own] = nil end
	end, number = function() return count end, close = function()
		following = {}
		if is_open or is_opening then lose("it was closed on this side") end
	end }
end
