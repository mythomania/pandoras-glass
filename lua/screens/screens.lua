-- The interface for the computer's screens and their arrangement, and trying an arrangement for a limited time.
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
-- How the content is rotated, compared to the screen itself.
--: ScreenRotation = OneOf("not", "a quarter", "a half", "three quarters")
--: DisplayMode = { width_pixels = Number, height_pixels = Number, refresh_rate_hertz = Number }
-- x, y: the top left corner among all screens, in logical pixels. scale: the screen's own pixels per logical pixel.
-- is_mirrored: left and right are swapped, before the rotation.
--: ScreenOn = {
--:   discriminator = "on", mode = DisplayMode, x = Number, y = Number, scale = Number, clockwise_rotation = ScreenRotation,
--:   is_mirrored = Boolean,
--: }
--: ScreenOff = { discriminator = "off" }
--: ScreenConfiguration = OneOf(ScreenOff, ScreenOn)
-- A screen as it was when it was listed.
-- name: the system's name of it, such as the connector. model: for people, such as the manufacturer and the type.
-- modes: what is recommended. Some screens also show other sizes.
-- is_asleep: whether it's dark for now, though it's configured and its windows stay on it.
-- model, width_mm, height_mm, is_asleep: nil if unknown. is_asleep can only be nil in what subscribe_to_changes reports.
--: Screen = {
--:   name = String, model = Optional(String), width_mm = Optional(Number), height_mm = Optional(Number), modes = List(DisplayMode),
--:   configuration = ScreenConfiguration, is_asleep = Optional(Boolean),
--: }
--: ScreenPlacement = { screen = Screen, configuration = ScreenConfiguration }
-- arrange: applies all placements at once or none, because moving one screen after the other would leave gaps or overlaps in between.
--   Screens without a placement stay as they are. Fails if the screens can't show that. "not now": the screens have been changed since they
--   were listed. The arrangement lasts until the desktop ends or something else arranges the screens.
-- check_arrangement: finds out whether arrange would succeed, without changing anything. nil if only arranging tells.
-- subscribe_to_changes: reports all screens after each change. nil if they have to be listed again.
-- set_asleep: for all screens at once. They stay dark until there is input or until this is called with false. nil if it isn't supported.
local ScreenManager = {} --: is_interface(ScreenManager)
function ScreenManager.list(on_screen_manager_list_result)
	--: is(on_screen_manager_list_result, results.ResultCallback(List(Screen)))
	--: returns(Operation)
end
function ScreenManager.arrange(screen_placements, on_screen_manager_arrange_result)
	--: is(screen_placements, List(ScreenPlacement))
	--: is(on_screen_manager_arrange_result, results.ResultCallback(NoValue))
	--: returns(Operation)
end
ScreenManager.check_arrangement = {} --: is_interface_field(ScreenManager.check_arrangement, Optional(Function({ List(ScreenPlacement), results.ResultCallback(NoValue) }, { Operation })))
ScreenManager.subscribe_to_changes = {} --: is_interface_field(ScreenManager.subscribe_to_changes, Optional(Function({ results.EventListener(List(Screen)) }, { Operation })))
ScreenManager.set_asleep = {} --: is_interface_field(ScreenManager.set_asleep, Optional(Function({ Boolean, results.ResultCallback(NoValue) }, { Operation })))
local TemporaryArrangement = {} --: is_interface(TemporaryArrangement)
function TemporaryArrangement.keep(on_temporary_arrangement_keep_result)
	--: is(on_temporary_arrangement_keep_result, results.ResultCallback(NoValue))
	--: returns(Operation)
end
function TemporaryArrangement.restore(on_temporary_arrangement_restore_result)
	--: is(on_temporary_arrangement_restore_result, results.ResultCallback(NoValue))
	--: returns(Operation)
end

-- Restores the previous arrangement after timeout_ms, unless `keep` or `restore` of the TemporaryArrangement is called before, because
-- whoever arranges screens may not see anything afterwards.
-- on_timeout_restore: gets the result of restoring the arrangement after the timeout. From then on, `keep` fails.
function M.arrange_temporarily(event_loop, screen_manager, placements, timeout_ms, callback, on_timeout_restore)
	--: is(event_loop, results.EventLoop); is(screen_manager, ScreenManager); is(placements, List(ScreenPlacement)); is(timeout_ms, Number)
	--: is(callback, results.ResultCallback(TemporaryArrangement)); is(on_timeout_restore, results.ResultCallback(NoValue))
	--: returns(Operation)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(screen_manager.list(function(list_result)
		--: is(list_result, results.Result(List(Screen)))
		if list_result.discriminator ~= "done" then return callback(list_result) end
		steps.set_current_operation(screen_manager.arrange(placements, function(arrange_result)
			--: is(arrange_result, results.Result(NoValue))
			if arrange_result.discriminator ~= "done" then return callback(arrange_result) end
			local is_settled, is_restored = false, false
			local function restore(done)
				--: is(done, results.ResultCallback(NoValue))
				--: returns(Operation)
				is_settled, is_restored = true, true
				return M.restore_arrangement(screen_manager, list_result.value, done)
			end
			event_loop.schedule(function()
				if not is_settled then restore(on_timeout_restore) end
			end, event_loop.now_ms() + timeout_ms)
			local temporary_arrangement = { keep = function(done)
				if is_restored then
					return results.deliver_later(event_loop, done, results.failed("the earlier arrangement is already being restored"))
				end
				is_settled = true
				return results.deliver_later(event_loop, done, results.success_without_value)
			end, restore = restore } --: is(temporary_arrangement, TemporaryArrangement)
			callback(results.success(temporary_arrangement))
		end))
	end))
	return steps.operation
end

-- Arranges the screens of an earlier list as they were then. Screens that are no longer there are left out.
function M.restore_arrangement(screen_manager, previous_screens, callback)
	--: is(screen_manager, ScreenManager); is(previous_screens, List(Screen)); is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(screen_manager.list(function(list_result)
		--: is(list_result, results.Result(List(Screen)))
		if list_result.discriminator ~= "done" then return callback(list_result) end
		local placements = {} --: is(placements, List(ScreenPlacement))
		for _, screen in ipairs(list_result.value) do
			for _, previous_screen in ipairs(previous_screens) do
				if previous_screen.name == screen.name and previous_screen.model == screen.model then
					placements[#placements + 1] = { screen = screen, configuration = previous_screen.configuration }
				end
			end
		end
		steps.set_current_operation(screen_manager.arrange(placements, callback))
	end))
	return steps.operation
end

M.ScreenManager, M.TemporaryArrangement = ScreenManager, TemporaryArrangement
M.screens_interface_function_effects = {
	[ScreenManager.list] = { changes_nothing_observable = true },
	[ScreenManager.arrange] = { is_safe_to_repeat = true },
	[ScreenManager.check_arrangement] = { changes_nothing_observable = true },
	[ScreenManager.subscribe_to_changes] = { changes_nothing_observable = true },
	[ScreenManager.set_asleep] = { is_safe_to_repeat = true },
	[TemporaryArrangement.keep] = { is_safe_to_repeat = true },
	[TemporaryArrangement.restore] = { is_safe_to_repeat = true },
}
--: is(M.screens_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
