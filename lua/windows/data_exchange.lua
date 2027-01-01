-- The clipboard and drag and drop on Windows, for all windows of this program. Windows has no primary selection, so "primary" has no effect
-- and never has data.
local window_events = require("windows.window_events")
local clipboard_formats = require("windows.formats")
local memories = require("bind.memory")
local data_exchange_interface = require("window.data_exchange")
local windows = require("window.window")
local win = require("c.win")

--: local DataSource = data_exchange_interface.DataSource
--: local DataOffer = data_exchange_interface.DataOffer
--: local NativeWindowEvent = window_events.NativeWindowEvent
--: local OfferedFormat = clipboard_formats.OfferedFormat
-- schedule(callback): Calls callback() during the next poll of the window that reads the data.
--: ScheduleCallback = Function({ Function({}, {}) }, {})
-- handle_native_event(event): Must be called for every event that belongs to no window.
-- clear_selection(selection_name): Empties the clipboard if it contains data of this program.
-- get_data_offer(selection_name, schedule): Returns nil if the clipboard is empty or can't be read.
-- read_drag_event(event, schedule): Returns the phase and the dragged data of a WIN_DRAGGED_OVER event; nil if its drag is unknown.
-- start_drag(data_source, icon_window, callback): Returns whether the drag has started. icon_window: The window that follows the pointer.
--   callback(): Called when the drag has ended, before on_offer_ended.
-- render_all_formats(): Gives the data of this program to Windows in all formats, so that it stays in the clipboard after the program
--   ends. Only includes data that its source provides immediately.
--: DataExchange = { handle_native_event = Function({ NativeWindowEvent }, {}), set_data_source = Function({ data_exchange_interface.SelectionName, DataSource }, {}), clear_selection = Function({ data_exchange_interface.SelectionName }, {}), get_data_offer = Function({ data_exchange_interface.SelectionName, ScheduleCallback }, { Optional(DataOffer) }), read_drag_event = Function({ NativeWindowEvent, ScheduleCallback }, { Optional(windows.DragPhase), Optional(DataOffer) }), start_drag = Function({ DataSource, Optional(win.win_window), Function({}, {}) }, { Boolean }), render_all_formats = Function({}, {}) }
--: FormattedDataSource = { data_source = DataSource, formats = List(OfferedFormat) }

local DRAG_PHASES = { [0] = "enter", "move", "leave", "drop" } --: is(DRAG_PHASES, Map(Number, windows.DragPhase))
local function do_nothing() end

return function(c, memory, log)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(log, Function({ String }, {}))
	--: returns(DataExchange)
	local formats = clipboard_formats(c, memory)
	-- clipboard_source, dragged_source: Data of this program. hovering_offer: The data of any program that is dragged over a window of this
	-- program.
	local clipboard_source, dragged_source, hovering_offer, on_drag_ended = nil, nil, nil, do_nothing
	--: is(clipboard_source, Optional(FormattedDataSource)); is(dragged_source, Optional(FormattedDataSource)); is(hovering_offer, Optional(DataOffer)); is(on_drag_ended, Function({}, {}))
	-- By the request id that win_ask returned.
	local pending_reads = {}
	--: is(pending_reads, Map(Number, Function({ Optional(String) }, {})))

	local function create_format_ids_buffer(offered_formats)
		--: is(offered_formats, List(OfferedFormat))
		--: returns(memories.Doubles)
		local format_ids = memory.Doubles(#offered_formats)
		for index, offered_format in ipairs(offered_formats) do format_ids:set(index - 1, offered_format.format_id) end
		return format_ids
	end

	-- Calls callback(bytes) once, immediately or later, or callback(nil) if the data isn't available in this format.
	local function render_format(formatted_source, format_id, callback)
		--: is(formatted_source, Optional(FormattedDataSource)); is(format_id, Number); is(callback, Function({ Optional(String) }, {}))
		--: returns()
		for _, offered_format in ipairs(formatted_source and formatted_source.formats or {}) do
			if formatted_source and offered_format.format_id == format_id then
				local is_answered = false
				return formatted_source.data_source.provide_data(offered_format.media_type, function(bytes)
					if is_answered then return end
					is_answered = true
					callback(bytes and offered_format.encode(bytes))
				end)
			end
		end
		callback(nil)
	end

	local function create_offer_from_formats(format_ids, is_dragged, schedule)
		--: is(format_ids, List(Number)); is(is_dragged, Boolean); is(schedule, ScheduleCallback)
		--: returns(DataOffer)
		local formats_by_media_type, media_types = formats.find_available_formats(format_ids), {}
		--: is(media_types, Map(String, Boolean))
		for media_type in pairs(formats_by_media_type) do media_types[media_type] = true end
		return { media_types = media_types, read = function(media_type, callback)
			local available_format = formats_by_media_type[media_type]
			local request_id = available_format and c.win_ask(available_format.format_id, is_dragged and 1 or 0)
			if not available_format or not request_id then return schedule(function() callback(nil) end) end
			pending_reads[request_id] = function(bytes) schedule(function() callback(bytes and available_format.decode(bytes)) end) end
		end, set_accepted_type = do_nothing, finish_reading = do_nothing }
	end

	-- new_source: nil if the clipboard has no data of this program anymore.
	local function set_clipboard_source(new_source)
		--: is(new_source, Optional(FormattedDataSource))
		--: returns()
		local previous_source = clipboard_source
		clipboard_source = new_source
		local on_offer_ended = previous_source and previous_source.data_source.on_offer_ended
		if on_offer_ended then on_offer_ended("replaced") end
	end

	local function handle_native_event(event)
		--: is(event, NativeWindowEvent)
		--: returns()
		local event_type, event_values = event.event_type, event.event_values
		if event_type == c.WIN_ASKED then
			local request_id, format_id, is_dragged = event_values[1], event_values[2], event_values[3] == 1
			if not request_id or not format_id then return end
			render_format(is_dragged and dragged_source or not is_dragged and clipboard_source or nil, format_id, function(bytes) c.win_answer(request_id, memory.view(bytes or ""), bytes and 1 or 0) end)
		elseif event_type == c.WIN_GIVEN then
			local request_id, byte_count = event_values[1] or 0, event_values[2] or -1
			local callback = pending_reads[request_id]
			pending_reads[request_id] = nil
			local bytes = nil
			if byte_count >= 0 then
				local buffer = memory.Bytes(byte_count)
				local length = c.win_take(request_id, buffer)
				bytes = length and buffer:text(0, length)
			end
			if callback then callback(bytes) end
		elseif event_type == c.WIN_OFFER_GONE then set_clipboard_source(nil)
		elseif event_type == c.WIN_DRAG_ENDED then
			local formatted_source, callback = dragged_source, on_drag_ended
			dragged_source, on_drag_ended = nil, do_nothing
			callback()
			local on_offer_ended = formatted_source and formatted_source.data_source.on_offer_ended
			if on_offer_ended then on_offer_ended(event_values[1] == 1 and "accepted" or "canceled") end
		end
	end

	-- formatted_source: nil empties the clipboard.
	local function replace_clipboard(formatted_source)
		--: is(formatted_source, Optional(FormattedDataSource))
		--: returns()
		local has_succeeded = c.win_offer(create_format_ids_buffer(formatted_source and formatted_source.formats or {}))
		if has_succeeded then set_clipboard_source(formatted_source) else log("another program holds on to the clipboard") end
	end

	local data_exchange = {
		handle_native_event = handle_native_event,
		set_data_source = function(selection_name, data_source)
			--: is(selection_name, data_exchange_interface.SelectionName); is(data_source, DataSource)
			if selection_name == "clipboard" then replace_clipboard({ data_source = data_source, formats = formats.list_offered_formats(data_source.media_types) }) end
		end,
		clear_selection = function(selection_name)
			--: is(selection_name, data_exchange_interface.SelectionName)
			if selection_name == "clipboard" and clipboard_source then replace_clipboard(nil) end
		end,
		get_data_offer = function(selection_name, schedule)
			--: is(selection_name, data_exchange_interface.SelectionName); is(schedule, ScheduleCallback)
			if selection_name ~= "clipboard" then return nil end
			if clipboard_source then return data_exchange_interface.create_local_offer(clipboard_source.data_source, schedule) end
			local max_format_count = 64
			while true do
				local buffer = memory.Doubles(max_format_count)
				local format_count = c.win_offered(buffer)
				if not format_count or format_count == 0 then return nil end
				if format_count <= max_format_count then
					local format_ids = {}
					--: is(format_ids, List(Number))
					for index = 1, format_count do format_ids[index] = buffer:get(index - 1) end
					return create_offer_from_formats(format_ids, false, schedule)
				end
				max_format_count = format_count
			end
		end,
		read_drag_event = function(event, schedule)
			--: is(event, NativeWindowEvent); is(schedule, ScheduleCallback)
			local drag_phase = DRAG_PHASES[event.event_values[3] or 0]
			if drag_phase == "enter" then
				local format_ids = {}
				--: is(format_ids, List(Number))
				for number in event.text:gmatch("%d+") do format_ids[#format_ids + 1] = tonumber(number) end
				local formatted_source = dragged_source
				local data_offer = formatted_source and event.event_values[4] == 1 and data_exchange_interface.create_local_offer(formatted_source.data_source, schedule) or create_offer_from_formats(format_ids, true, schedule)
				data_offer.set_accepted_type = function(media_type) c.win_drag_take(media_type and 1 or 0) end
				data_offer.finish_reading = function() c.win_drag_done() end
				hovering_offer = data_offer
			end
			local data_offer = hovering_offer
			if drag_phase == "leave" or drag_phase == "drop" then hovering_offer = nil end
			if data_offer and drag_phase then return drag_phase, data_offer end
			return nil, nil
		end,
		start_drag = function(data_source, icon_window, callback)
			--: is(data_source, DataSource); is(icon_window, Optional(win.win_window)); is(callback, Function({}, {}))
			local formatted_source = { data_source = data_source, formats = formats.list_offered_formats(data_source.media_types) } --: is(formatted_source, FormattedDataSource)
			if dragged_source or #formatted_source.formats == 0 or not c.win_drag(create_format_ids_buffer(formatted_source.formats), icon_window) then return false end
			dragged_source, on_drag_ended = formatted_source, callback
			return true
		end,
		render_all_formats = function()
			local formatted_source = clipboard_source
			for _, offered_format in ipairs(formatted_source and formatted_source.formats or {}) do
				render_format(formatted_source, offered_format.format_id, function(bytes) if bytes then c.win_leave(offered_format.format_id, memory.view(bytes)) end end)
			end
		end,
	}
	--: is(data_exchange, DataExchange)
	return data_exchange
end
