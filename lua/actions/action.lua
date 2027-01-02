-- Actions that any input surface can invoke: a key, a menu, a palette, a drag or a control. An action doesn't depend on which one it was.
-- Arguments are JSON values. An object is passed as its address. Based on ~/git/interact, packages/actions.
local json = require("web.json")
local cancelable_operations = require("actions.cancelable_operations")

local M = {}

--: ActionArguments = Map(String, json.Json)
-- label, secondary_text: Shown to the user.
--: ParameterChoice = { value = json.Json, label = String, secondary_text = Optional(String) }
-- label: The text of the question; nil: the action's label.
-- get_initial_text(arguments): Returns the text to propose, based on the arguments given so far.
-- complete_typed_text(typed_text, arguments): Returns the value that a typed text is taken as, for handlers that show it before it is confirmed.
-- value_type: The kind of value, such as the name of a type. The handlers of argument requests know these.
-- choices: The only allowed values, for handlers that show them; nil: any value of that type.
-- list_choices_for_input(input_text): Returns further choices that depend on the typed text, such as one with a number. They are shown
--   first.
-- resolve_with_arguments(arguments): Returns the parameter to use after these arguments were given, for one whose choices depend on them.
--   Returns nil to use this one unchanged.
--: ActionParameter = { label = Optional(String), get_initial_text = Optional(Function({ ActionArguments }, { String })), name = String, value_type = String, choices = Optional(List(ParameterChoice)), list_choices_for_input = Optional(Function({ String }, { List(ParameterChoice) })), resolve_with_arguments = Optional(Function({ ActionArguments }, { Optional(ActionParameter) })), complete_typed_text = Optional(Function({ String, ActionArguments }, { String })) }
--: is_data_type(ActionParameter)
-- How the action was invoked. position_px: The position in the window, if there was one.
--: ActionTrigger = { input_surface = String, position_px = Optional({ x = Number, y = Number }) }
-- trigger: Only for handlers of argument requests. finish(): Must be called when the action has ended.
--: ActionContext = { trigger = ActionTrigger, cancelable_operation = cancelable_operations.CancelableOperation, finish = Function({}, {}) }
--: is_data_type(ActionContext)
--: Action = { id = String, required_parameters = List(ActionParameter), run = Function({ ActionArguments, ActionContext }, {}) }
--: is_data_type(Action)
--: ArgumentRequest = { action = Action, arguments = ActionArguments, trigger = ActionTrigger, cancelable_operation = cancelable_operations.CancelableOperation }
--: ArgumentRequestHandler = Function({ ActionParameter, ArgumentRequest, Function({ Optional(json.Json) }, {}) }, { Boolean })
--: Invoke = Function({ Action, ActionArguments, ActionTrigger }, {})
-- request_argument(parameter, request, callback): Returns whether it handles this parameter. If so, it calls callback(value) once,
--   immediately or later, or callback(nil) if the user canceled.
-- start_operation(): As in actions.cancelable_operations.
--: ActionInvokerDependencies = { request_argument = ArgumentRequestHandler, start_operation = Function({}, { cancelable_operations.CancelableOperation }) }
--: is_data_type(ActionInvokerDependencies)

-- Returns invoke(action, arguments, trigger), which requests the missing arguments in order and then runs the action. The action doesn't
-- run if the user cancels, if the operation is canceled, or if no handler accepts a parameter.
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

-- Returns a handler that passes each request to the first of these handlers that accepts it.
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
