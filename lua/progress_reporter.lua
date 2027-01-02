-- Is told how far a long task is. Whoever starts the task passes one in.
local M = {}

-- completed_task_fraction: from 0 to 1, nil if nobody knows. current_task_step: for display, such as "Downloading Firefox".
--: TaskProgress = { completed_task_fraction = Optional(Number), current_task_step = String }

local ProgressReporter = {} --: is_interface(ProgressReporter)
function ProgressReporter.report_task_progress(task_progress)
	--: is(task_progress, TaskProgress)
	--: returns()
end

M.ProgressReporter = ProgressReporter
return M
