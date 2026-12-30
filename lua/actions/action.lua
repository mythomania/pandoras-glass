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
local cancelable_operations = require("actions.cancelable_operations")

local M = {}

--: ActionArguments = Map(String, json.Json)
--: ParameterChoice = { value = json.Json, label = String, secondary_text = Optional(String) }
-- label: what the question says, if not what the action's does. begins: what is proposed, from what was given before it
--: ActionParameter = { label = Optional(String), get_initial_text = Optional(Function({ ActionArguments }, { String })), name = String, value_type = String, choices = Optional(List(ParameterChoice)), list_choices_for_input = Optional(Function({ String }, { List(ParameterChoice) })), resolve_with_arguments = Optional(Function({ ActionArguments }, { Optional(ActionParameter) })) }
--: ActionTrigger = { input_surface = String, position_px = Optional({ x = Number, y = Number }) }
--: ActionContext = { trigger = ActionTrigger, cancelable_operation = cancelable_operations.CancelableOperation, finish = Function({}, {}) }
--: Action = { id = String, required_parameters = List(ActionParameter), run = Function({ ActionArguments, ActionContext }, {}) }
--: ArgumentRequest = { action = Action, arguments = ActionArguments, trigger = ActionTrigger, cancelable_operation = cancelable_operations.CancelableOperation }
--: ArgumentRequestHandler = Function({ ActionParameter, ArgumentRequest, Function({ Optional(json.Json) }, {}) }, { Boolean })
--: Invoke = Function({ Action, ActionArguments, ActionTrigger }, {})
--: ActionInvokerDependencies = { request_argument = ArgumentRequestHandler, start_operation = Function({}, { cancelable_operations.CancelableOperation }) }

function M.create_invoker(dependencies)
	--: is(dependencies, ActionInvokerDependencies)
	--: returns(Invoke)
	return function(action, initial_arguments, trigger)
		local operation, arguments = dependencies.start_operation(), {}
		--: is(arguments, ActionArguments)
		for name, value in pairs(initial_arguments) do arguments[name] = value end
		local function request_missing_arguments(parameter_index)
			--: is(parameter_index, Number)
			--: returns()
			if operation.is_operation_canceled() then return end
			local parameter = action.required_parameters[parameter_index]
			if not parameter then return action.run(arguments, { trigger = trigger, cancelable_operation = operation, finish = operation.mark_finished }) end
			if arguments[parameter.name] ~= nil then
				request_missing_arguments(parameter_index + 1)
				return
			end
			local is_answered = false
			local is_handled = dependencies.request_argument(parameter, { action = action, arguments = arguments, trigger = trigger, cancelable_operation = operation }, function(value)
				if is_answered then return end
				is_answered = true
				if value == nil then return operation.mark_finished() end
				arguments[parameter.name] = value
				request_missing_arguments(parameter_index + 1)
			end)
			if not is_handled then operation.mark_finished() end
		end
		request_missing_arguments(1)
	end
end

function M.combine_argument_request_handlers(handlers)
	--: is(handlers, List(ArgumentRequestHandler))
	--: returns(ArgumentRequestHandler)
	return function(parameter, request, callback)
		for _, handler in ipairs(handlers) do
			if handler(parameter, request, callback) then return true end
		end
		return false
	end
end

return M
