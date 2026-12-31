-- desktop_notifier(tools, service, program_name) -> the notifications.notifier.Notifier of the program that shows notifications on this desktop. service: org.freedesktop.Notifications, as
-- dbus.service hands it out. program_name: who says it, for people
--
-- What it can't show, it says beforehand (Desktop Notifications Specification 1.3); the text is written so that "<" stays a "<". If that program ends, nobody knows whether anybody saw it.
local results_from_bus_calls = require("services.results_from_bus_calls")
local made = require("dbus.made.org_freedesktop_Notifications")
local notifiers = require("notifications.notifier")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local PATH = "/org/freedesktop/Notifications"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }
--: is(OPTIONS, services.CallOptions)
local URGENCIES = { low = 0, normal = 1, critical = 2 }
--: is(URGENCIES, Map(String, Number))
-- What NotificationClosed says.
local EXPIRED, DISMISSED = 1, 2
-- An action with this name is a click on the whole.
local WHOLE = "default"
local USUAL = -1
local ENTITIES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }

return function(tools, service, program_name)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	--: is(program_name, String)
	local object = service.object(PATH)
	local function abilities(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Set(String) }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return made.call.GetCapabilities(object, OPTIONS, done) end, fail, function(answer)
			local all = {} --: is(all, Set(String))
			for _, one in ipairs(answer.capabilities) do all[one] = true end
			next_(all)
		end)
	end

	local function show(notification, told)
		--: is(notification, notifiers.Notification)
		--: is(told, results.ResultCallback(notifiers.Reaction))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		abilities(steps, told, function(can)
			local id, is_over, is_unwanted, chosen = nil, false, false, nil
			--: is(id, Optional(Number)); is(chosen, Optional(notifiers.Reaction))
			local stops, early = {}, {}
			--: is(stops, List(Function({}, {}))); is(early, List(Function({}, {})))
			local function finish(result)
				--: is(result, results.Result(notifiers.Reaction))
				--: returns()
				if is_over then return end
				is_over = true
				for _, stop in ipairs(stops) do stop() end
				told(result)
			end
			local function lost(problem)
				--: is(problem, Optional(problems.Problem))
				--: returns()
				finish({ discriminator = "unclear", error_message = problem and problem.text or "the outcome is unknown" })
			end
			-- It can be chosen or closed before the answer with its number is here.
			local function once_known(f)
				--: is(f, Function({}, {}))
				--: returns()
				if id then f() else early[#early + 1] = f end
			end
			stops[#stops + 1] = made.hear.ActionInvoked(object, function(signal, problem)
				if not signal then return lost(problem) end
				once_known(function()
					if signal.id ~= id then return end
					if signal.actionKey == WHOLE then chosen = { discriminator = "opened" } else chosen = { discriminator = "chosen", answer_index = tonumber(signal.actionKey) or 0 } end
					-- Some stay on the screen after that, but the person has decided.
					finish(results.success(chosen))
				end)
			end)
			stops[#stops + 1] = made.hear.NotificationClosed(object, function(signal, problem)
				if not signal then return lost(problem) end
				once_known(function()
					if signal.id ~= id then return end
					if signal.reason == EXPIRED then return finish({ discriminator = "done", value = { discriminator = "expired" } }) end
					if signal.reason == DISMISSED then return finish({ discriminator = "done", value = { discriminator = "dismissed" } }) end
					lost(nil)
				end)
			end)
			stops[#stops + 1] = object.subscribe_to_availability(function(is_there, problem) if not is_there then lost(problem) end end)
			local function take_back(own)
				--: is(own, Number)
				--: returns()
				made.call.CloseNotification(object, own, OPTIONS, function() end)
				finish({ discriminator = "stopped" })
			end
			local actions = {} --: is(actions, List(String))
			if can.actions then
				actions = { WHOLE, "" }
				for i, one in ipairs(notification.answers) do
					actions[#actions + 1] = tostring(i)
					actions[#actions + 1] = one
				end
			end
			local text = notification.text
			if can["body-markup"] then text = text:gsub("[&<>]", ENTITIES) end
			local hints = { urgency = values.variant("y", values.number(URGENCIES[notification.urgency] or 1)) }
			made.call.Notify(object, program_name, 0, "", notification.title, text, actions, hints, math.floor(notification.shown_ms or USUAL), OPTIONS, function(answer, problem)
				if is_over then return end
				if not answer then return finish(results_from_bus_calls.error_result_from_problem(problem, true)) end
				id = answer.id
				if is_unwanted then return take_back(answer.id) end
				for _, f in ipairs(early) do f() end
			end)
			steps.set_current_operation({ cancel = function()
				if is_over then return end
				-- Without its number it can't be taken back yet.
				is_unwanted = true
				local own = id
				if own then take_back(own) end
			end })
		end)
		return steps.operation
	end

	local made = { find_abilities = function(told)
		--: is(told, results.ResultCallback(notifiers.Abilities))
		local steps = results.create_operation_sequence()
		abilities(steps, told, function(can)
			local own = { has_answers = can.actions == true, says_what_became_of_it = true } --: is(own, notifiers.Abilities)
			told(results.success(own))
		end)
		return steps.operation
	end, show_notification = show } --: is(made, notifiers.Notifier)
	return made
end
