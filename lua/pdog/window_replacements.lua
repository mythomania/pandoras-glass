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
local weak_maps = require("web.weak_map")

local M = {}

--: local ResourceWindow = resource_windows.ResourceWindow
--: local ActionInCurrentWindow = resource_windows.ActionInCurrentWindow
--: FinishedReplacement = { new_window = ResourceWindow, has_same_undo_history = Boolean }
-- actions_waiting_for_new_window: nil unless the window is being replaced.
--: WindowReplacement = { actions_waiting_for_new_window = Optional(List(ActionInCurrentWindow)), finished_replacement = Optional(FinishedReplacement) }

function M.create_window_replacements()
	--: returns(resource_windows.WindowReplacements)
	local replacement_by_window = weak_maps.create() --: is(replacement_by_window, weak_maps.WeakTable(ResourceWindow, WindowReplacement))

	local function run_in_current_window(window, act)
		--: is(window, ResourceWindow); is(act, ActionInCurrentWindow)
		--: returns()
		local replacement = replacement_by_window.get(window)
		local waiting_actions, finished_replacement = replacement and replacement.actions_waiting_for_new_window, replacement and replacement.finished_replacement
		if waiting_actions then
			waiting_actions[#waiting_actions + 1] = act
			return
		end
		if not finished_replacement then return act(window, true) end
		run_in_current_window(finished_replacement.new_window, function(current_window, has_same_undo_history) act(current_window, has_same_undo_history and finished_replacement.has_same_undo_history) end)
	end

	return { begin_replacement = function(window)
		local replacement = replacement_by_window.get(window)
		if not replacement or not replacement.actions_waiting_for_new_window then replacement_by_window.set(window, { actions_waiting_for_new_window = {}, finished_replacement = nil }) end
	end, finish_replacement = function(window, new_window, has_same_undo_history)
		local replacement = replacement_by_window.get(window)
		local waiting_actions = replacement and replacement.actions_waiting_for_new_window or {}
		replacement_by_window.set(window, { actions_waiting_for_new_window = nil, finished_replacement = new_window and { new_window = new_window, has_same_undo_history = has_same_undo_history } or nil })
		for _, act in ipairs(waiting_actions) do run_in_current_window(window, act) end
	end, run_in_current_window = run_in_current_window }
end

return M
