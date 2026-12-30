-- One action for every surface: a key, a menu, a palette, a drag and a control all invoke the same one, and it doesn't know which. From ~/git/interact, packages/actions.
--
--   Action: id. needs: what it can't run without. run(args, context): context.trigger: how it was called, which only asks read; context.work: whether it was called off;
--     context.finish(): once it's over
--   Param: name. wants: what kind of value, a word that asks know, such as the name of a type. choices: it's one of these values, for an ask that shows them; nil: any of that kind
--       typed(words) -> more of them, which depend on what the person types, such as one with a number; they come first
--       for_given(args) -> the param as it is once these were given, for one whose choices depend on an earlier answer; nil: as it is
--     Choice: value. label, note: for the person
--   Trigger: via: which surface; at: where in the window it was, if it was somewhere
--   Ask(param, asking, got) -> whether it's the one that gets this argument. got(value): once, later or at once; got(nil): the person didn't give one, and nothing runs
--
--   invoking.new({ ask, start }) -> invoke(action, given, trigger). start: pending's. What is given isn't asked for
--   invoking.first(asks) -> an Ask: the first that gets this one
-- Values are JSON, as what things take is: a thing is given by its address.
local json = require("web.json")
local pending = require("actions.cancelable_operations")

local M = {}

--: Args = Map(String, json.Json)
--: Choice = { value = json.Json, label = String, secondary_text = Optional(String) }
-- label: what the question says, if not what the action's does. begins: what is proposed, from what was given before it
--: Param = { label = Optional(String), get_initial_text = Optional(Function({ Args }, { String })), name = String, value_type = String, choices = Optional(List(Choice)), list_choices_for_input = Optional(Function({ String }, { List(Choice) })), for_given = Optional(Function({ Args }, { Optional(Param) })) }
--: Trigger = { via = String, position_px = Optional({ x = Number, y = Number }) }
--: Context = { trigger = Trigger, work = pending.Work, finish = Function({}, {}) }
--: Action = { id = String, required_parameters = List(Param), run = Function({ Args, Context }, {}) }
--: ArgumentRequest = { action = Action, arguments = Args, trigger = Trigger, work = pending.Work }
--: ArgumentRequestHandler = Function({ Param, ArgumentRequest, Function({ Optional(json.Json) }, {}) }, { Boolean })
--: Invoke = Function({ Action, Args, Trigger }, {})
--: Options = { ask = ArgumentRequestHandler, start = Function({}, { pending.Work }) }

function M.new(o)
	--: is(o, Options)
	--: returns(Invoke)
	return function(action, given, trigger)
		local work, args = o.start(), {}
		--: is(args, Args)
		for name, value in pairs(given) do args[name] = value end
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			if work.is_stopped() then return end
			local param = action.required_parameters[i]
			if not param then return action.run(args, { trigger = trigger, work = work, finish = work.mark_finished }) end
			if args[param.name] ~= nil then
				go_on(i + 1)
				return
			end
			local is_got = false
			local is_asked = o.ask(param, { action = action, arguments = args, trigger = trigger, work = work }, function(value)
				if is_got then return end
				is_got = true
				if value == nil then return work.mark_finished() end
				args[param.name] = value
				go_on(i + 1)
			end)
			if not is_asked then work.mark_finished() end
		end
		go_on(1)
	end
end

function M.combine_argument_request_handlers(asks)
	--: is(asks, List(ArgumentRequestHandler))
	--: returns(ArgumentRequestHandler)
	return function(param, asking, got)
		for _, ask in ipairs(asks) do
			if ask(param, asking, got) then return true end
		end
		return false
	end
end

return M
