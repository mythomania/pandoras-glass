-- What was begun and isn't over yet, so that one place can call it off, the latest first. From ~/git/interact, packages/actions.
--
--   pending.new() -> Pending: start() -> Work. cancel() -> whether there was anything to call off. is_active()
--   Work: is_stopped(). when_stopped(f): f runs once if it's called off; the last f given is the one. done(): it's over, however it ended
local M = {}

--: CancelableOperation = { is_operation_canceled = Function({}, { Boolean }), set_cancel_callback = Function({ Function({}, {}) }, {}), mark_finished = Function({}, {}) }
--: CancelableOperations = { start = Function({}, { CancelableOperation }), cancel_latest = Function({}, { Boolean }), has_operations = Function({}, { Boolean }) }
--: OperationState = { was_canceled = Boolean, on_cancel = Optional(Function({}, {})) }

function M.create_operations()
	--: returns(CancelableOperations)
	local operations = {} --: is(operations, List(OperationState))
	local function remove_operation(operation)
		--: is(operation, OperationState)
		--: returns()
		for index, other_operation in ipairs(operations) do
			if other_operation == operation then
				table.remove(operations, index)
				return
			end
		end
	end
	return {
		start = function()
			local operation = { was_canceled = false, on_cancel = nil } --: is(operation, OperationState)
			operations[#operations + 1] = operation
			return { is_operation_canceled = function() return operation.was_canceled end, set_cancel_callback = function(callback) operation.on_cancel = callback end, mark_finished = function() remove_operation(operation) end }
		end,
		cancel_latest = function()
			local operation = table.remove(operations)
			if not operation then return false end
			operation.was_canceled = true
			local on_cancel = operation.on_cancel
			if on_cancel then on_cancel() end
			return true
		end,
		has_operations = function() return #operations > 0 end,
	}
end

return M
