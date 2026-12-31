-- The screens of a computer and how they are arranged.
--
--   Screens:
--     list(told): all that are connected, also those that show nothing
--     arrange(placements, told): all at once, or nothing: moving one after the other would have times at which they overlap or leave a gap. Screens that aren't in it stay as they
--       are. Fails if that can't be shown, and is "not now" if somebody else has changed the screens since they were listed. It lasts
--       until the desktop ends or somebody else arranges them; what holds longer is in the desktop's own settings
--     check(placements, told): whether arrange would do it, without doing it. nil where only doing it tells
--     follow(follower): all screens, whenever something about them changed. nil if they can only be looked at again
--     change_whether_asleep(whether, told): all of them at once: dark until somebody touches the mouse, a key or the like, or this is asked again. nil if that can't be done
--   Screen: as it was when it was told.
--     name: what it's called here, such as the plug it's on. model: for people, such as its maker and type, nil if nobody knows. width_mm, height_mm: nil if nobody knows
--     modes: what it can show; some show other sizes, too. shown: nil if it's off
--     is_asleep: it's dark for now, though it is shown and what is on it stays where it is. nil if nobody says so, which can be so only for what follow tells
--   Placement: shown: nil turns it off
--   Shown: mode; x, y: its upper left corner among all of them, in the units of what is on it. scale: how many of its pixels one of these is. turned: clockwise, how the picture is turned
--     against the screen. is_mirrored: left and right are swapped, before it's turned
--
--   screens.arrange_for_now(tools, screens, placements, ms, told, put_back_told) -> a Running: arranges, and tells a Trial. Unless keep or put_back is called within that time, all is
--     put back as it was, and put_back_told gets what became of that: whoever arranges screens may not see anything afterwards
--   screens.put_back(screens, before, told) -> a Running: as they were in an earlier list, those that are still there
--   Trial: keep(told), put_back(told)
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: ScreenRotation = OneOf("not", "a quarter", "a half", "three quarters")
--: DisplayMode = { width_pixels = Number, height_pixels = Number, refresh_rate_hertz = Number }
--: ScreenConfiguration = { mode = DisplayMode, x = Number, y = Number, scale = Number, clockwise_rotation = ScreenRotation, is_mirrored = Boolean }
--: Screen = { name = String, model = Optional(String), width_mm = Optional(Number), height_mm = Optional(Number), modes = List(DisplayMode), configuration = Optional(ScreenConfiguration), is_asleep = Optional(Boolean) }
--: ScreenPlacement = { screen = Screen, configuration = Optional(ScreenConfiguration) }
--: ScreenManager = { list = results.ReadOnly(Function({ results.ResultCallback(List(Screen)) }, { Running })), arrange = results.Idempotent(Function({ List(ScreenPlacement), results.ResultCallback(Nothing) }, { Running })), check_arrangement = Optional(results.ReadOnly(Function({ List(ScreenPlacement), results.ResultCallback(Nothing) }, { Running }))), subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(List(Screen)) }, { Running }))), set_asleep = Optional(results.Idempotent(Function({ Boolean, results.ResultCallback(Nothing) }, { Running }))) }
--: TemporaryArrangement = { keep = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), restore = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }

function M.arrange_temporarily(event_loop, screen_manager, placements, timeout_ms, callback, on_timeout_restore)
	--: is(event_loop, results.EventLoop)
	--: is(screen_manager, ScreenManager)
	--: is(placements, List(ScreenPlacement))
	--: is(timeout_ms, Number)
	--: is(callback, results.ResultCallback(TemporaryArrangement))
	--: is(on_timeout_restore, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(screen_manager.list(function(list_result)
		--: is(list_result, results.Result(List(Screen)))
		if list_result.discriminator ~= "done" then return callback(list_result) end
		steps.set_current_operation(screen_manager.arrange(placements, function(arrange_result)
			--: is(arrange_result, results.Result(Nothing))
			if arrange_result.discriminator ~= "done" then return callback(arrange_result) end
			local is_settled = false
			local function restore(on_restored)
				--: is(on_restored, results.ResultCallback(Nothing))
				--: returns(Running)
				is_settled = true
				return M.restore_arrangement(screen_manager, list_result.value, on_restored)
			end
			event_loop.schedule(function() if not is_settled then restore(on_timeout_restore) end end, event_loop.now_ms() + timeout_ms)
			local temporary_arrangement = { keep = function(on_kept)
				is_settled = true
				return results.deliver_later(event_loop, on_kept, results.success_without_value)
			end, restore = restore } --: is(temporary_arrangement, TemporaryArrangement)
			callback(results.success(temporary_arrangement))
		end))
	end))
	return steps.operation
end

function M.restore_arrangement(screen_manager, previous_screens, callback)
	--: is(screen_manager, ScreenManager)
	--: is(previous_screens, List(Screen))
	--: is(callback, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(screen_manager.list(function(list_result)
		--: is(list_result, results.Result(List(Screen)))
		if list_result.discriminator ~= "done" then return callback(list_result) end
		local placements = {} --: is(placements, List(ScreenPlacement))
		for _, screen in ipairs(list_result.value) do
			for _, previous_screen in ipairs(previous_screens) do
				if previous_screen.name == screen.name and previous_screen.model == screen.model then placements[#placements + 1] = { screen = screen, configuration = previous_screen.configuration } end
			end
		end
		steps.set_current_operation(screen_manager.arrange(placements, callback))
	end))
	return steps.operation
end

return M
