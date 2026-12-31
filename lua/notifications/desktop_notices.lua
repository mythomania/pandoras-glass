-- desktop_notices(tools, connection) -> the notifications.notices.Notices of a desktop: as long as somebody follows it, this program is the one that programs send their notifications to.
-- connection: to the bus of the person (dbus.connection), and only for this
--
-- There can be only one such program for a bus. While another has the name, nothing can be heard, and it's tried again. If nobody follows any more, the name is free again, and whoever
-- has sent something hears that it was closed. So whoever follows has to show what comes, as nobody else does.
local connections = require("dbus.connection")
local dbus_notes = require("dbus.notes")
local notices = require("notifications.notices")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

--: Tools = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.EventLoop)
--: Shown = { notice = notices.Notice, keys = List(String) }

local NAME, PATH = "org.freedesktop.Notifications", "/org/freedesktop/Notifications"
local DISMISSED, CLOSED, UNDEFINED = 2, 3, 4
local AGAIN_MS = 2000
local URGENCIES = { [0] = "low", "normal", "critical" }
--: is(URGENCIES, Map(Number, notices.Urgency))
-- A click on the whole: it isn't one of the choices.
local WHOLE = "default"

return function(tools, connection)
	--: is(tools, Tools)
	--: is(connection, connections.Connection)
	local bus = services(connection, dbus_notes)
	local last = 0
	-- Which one each is, whether or not it is shown any more.
	local ids = weak_map() --: is(ids, Map(notices.Notice, Number))
	return { follow = function(follower)
		--: is(follower, results.EventListener(notices.Happening))
		local steady, is_stopped, shown, has_missed = results.create_order_enforcing_listener(follower), false, {}, false
		--: is(shown, Map(Number, Shown))
		local release = function() end
		local function signal_closed(id, reason)
			--: is(id, Number)
			--: is(reason, Number)
			--: returns()
			connection:signal(PATH, NAME, "NotificationClosed", "uu", function(to)
				to:u(id)
				to:u(reason)
			end)
		end
		local function answered(id, f)
			--: is(id, Number)
			--: is(f, Function({ Shown }, {}))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local own = shown[id]
				if not own then return results.deliver_later(tools, told, results.failed("it isn't shown any more")) end
				f(own)
				return results.deliver_later(tools, told, results.success_without_value)
			end
		end

		local function came(call)
			--: is(call, connections.Call)
			--: returns()
			local from = call.body
			local program, replaced, _, title, text = from:s(), from:u(), from:s(), from:s(), from:s()
			local actions = wire.items(from, 4, function(own) return own:s() end)
			local hints = wire.map(from, function(own) return own:s() end, values.read_variant)
			local answers, keys = {}, {}
			--: is(answers, List(String)); is(keys, List(String))
			for i = 1, #actions - 1, 2 do
				local key, label = actions[i], actions[i + 1]
				if key and label and key ~= WHOLE then answers[#answers + 1], keys[#keys + 1] = label, key end
			end
			local before = replaced ~= 0 and shown[replaced] or nil
			if not before then last = last % 0xffffffff + 1 end
			local id = before and replaced or last
			local urgency = values.find_value(hints, "urgency")
			local function dismiss(told)
				--: is(told, results.ResultCallback(results.NoValue))
				--: returns(results.Operation)
				return answered(id, function()
				shown[id] = nil
				signal_closed(id, DISMISSED)
			end)(told) end
			local notice = { sender_name = program ~= "" and program or nil, title = title, text = text, urgency = URGENCIES[urgency and values.as_number(urgency) or 1] or "normal", answers = answers,
				sent_at_unix_seconds = tools.now_unix_seconds(), dismiss = dismiss, choose = #answers > 0 and function(answer, told)
					--: is(answer, Number)
					--: is(told, results.ResultCallback(results.NoValue))
					local key = keys[answer]
					if not key then return results.deliver_later(tools, told, results.failed("there is no such answer")) end
					return answered(id, function()
						shown[id] = nil
						connection:signal(PATH, NAME, "ActionInvoked", "us", function(to)
							to:u(id)
							to:s(key)
						end)
						signal_closed(id, DISMISSED)
					end)(told)
				end or nil, is_same_as = function(other) return ids[other] == id end }
			--: is(notice, notices.Notice)
			call.reply("u", function(to) to:u(id) end)
			ids[notice] = id
			local own = { notice = notice, keys = keys } --: is(own, Shown)
			shown[id] = own
			if before then steady.on_event({ discriminator = "changed", notice = notice }) else steady.on_event({ discriminator = "came", notice = notice }) end
		end

		local function serve(call)
			--: is(call, connections.Call)
			local member = call.message.member
			if member == "Notify" and call.message.signature == "susssasa{sv}i" then return came(call) end
			if member == "CloseNotification" and call.message.signature == "u" then
				local id = call.body:u()
				local own = shown[id]
				call.reply("", function() end)
				if not own then return end
				shown[id] = nil
				signal_closed(id, CLOSED)
				return steady.on_event({ discriminator = "taken back", notice = own.notice })
			end
			if member == "GetCapabilities" then
				return call.reply("as", function(to) to:array(4, function()
					to:s("actions")
					to:s("body")
				end) end)
			end
			if member == "GetServerInformation" then
				return call.reply("ssss", function(to) for _, one in ipairs({ "Pandora's Glass", "pdog", "1", "1.3" }) do to:s(one) end end)
			end
			call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "there is no " .. (member or "such thing"))
		end
		--: is(serve, connections.Serve)

		local try = function() end
		try = function()
			if is_stopped then return end
			release = bus.offer(NAME, serve, function(problem)
				--: is(problem, Optional(problems.Problem))
				if is_stopped then return end
				if problem then
					has_missed = true
					steady.on_interrupted(problem.text)
					return tools.schedule(try, tools.now_ms() + AGAIN_MS)
				end
				steady.on_started({ can_have_missed_events = has_missed })
			end)
		end
		tools.schedule(try, tools.now_ms())
		return { cancel = function()
			if is_stopped then return end
			is_stopped = true
			tools.schedule(try, nil)
			for id in pairs(shown) do signal_closed(id, UNDEFINED) end
			shown = {}
			release()
		end }
	end }
end
