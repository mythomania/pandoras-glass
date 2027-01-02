-- Which window took the place of which, as a file's window is replaced by a new one when the file gets another address. Something that
-- was begun in a window, such as an undoable change or Undo itself, can end after that, and belongs to the window that is there then.
--
--   create_window_replacements() -> WindowReplacements of pdog.resource_window:
--     begin_replacement(window): from now on, what ends in this window waits for the new one
--     finish_replacement(window, new_window, has_same_undo_history): has_same_undo_history: the new window was opened with the steps
--       for Undo that the other one had when the replacement began. new_window: nil: it couldn't be opened, so the window stays
--     run_in_current_window(window, act): act(the window that is there now, has_same_undo_history), at once or after the replacement;
--       has_same_undo_history is true if it's this window itself
--: local resource_windows = require("pdog.resource_window")

local M = {}

--: local ResourceWindow = resource_windows.ResourceWindow
--: local ActionInCurrentWindow = resource_windows.ActionInCurrentWindow
--: FinishedReplacement = { new_window = ResourceWindow, has_same_undo_history = Boolean }

function M.create_window_replacements()
	--: returns(resource_windows.WindowReplacements)
	local finished_replacements = weak_map() --: is(finished_replacements, Map(ResourceWindow, FinishedReplacement))
	local waiting_actions = weak_map() --: is(waiting_actions, Map(ResourceWindow, List(ActionInCurrentWindow)))

	local function run_in_current_window(window, act)
		--: is(window, ResourceWindow); is(act, ActionInCurrentWindow)
		--: returns()
		local waiting = waiting_actions[window]
		if waiting then
			waiting[#waiting + 1] = act
			return
		end
		local replacement = finished_replacements[window]
		if not replacement then return act(window, true) end
		run_in_current_window(replacement.new_window, function(current_window, has_same_undo_history) act(current_window, has_same_undo_history and replacement.has_same_undo_history) end)
	end

	return { begin_replacement = function(window) waiting_actions[window] = waiting_actions[window] or {} end, finish_replacement = function(window, new_window, has_same_undo_history)
		local waiting = waiting_actions[window] or {}
		waiting_actions[window] = nil
		if new_window then finished_replacements[window] = { new_window = new_window, has_same_undo_history = has_same_undo_history } end
		for _, act in ipairs(waiting) do run_in_current_window(window, act) end
	end, run_in_current_window = run_in_current_window }
end

return M
