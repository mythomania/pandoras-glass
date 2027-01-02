-- Tells a long task that its result isn't wanted anymore. Whoever starts the task passes one in.
local M = {}

-- What a task returns that has stopped because of the signal.
--: TaskCanceled = { discriminator = "task canceled" }
M.task_canceled = { discriminator = "task canceled" } --: is(M.task_canceled, TaskCanceled)

local CancellationSignal = {} --: is_interface(CancellationSignal)
function CancellationSignal.is_cancellation_requested()
	--: returns(Boolean)
end
-- Returns once cancellation is requested.
function CancellationSignal.await_cancellation_request()
	--: returns()
end

M.CancellationSignal = CancellationSignal
return M
