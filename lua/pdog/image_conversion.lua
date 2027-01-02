-- Converts many pictures for a window: says how far it is, can be stopped, and makes one change of all copies, so that one undo takes them back (docs/converting.md, "Converting many images at once"). No action calls it yet.
--
--   converting.new(options) -> ConvertingPictures. options:
--     image_converting: image.batch_conversion's. note_written(text, copies, told): pdog.undoable_actions's note_files_written. path_address(path): of what is there
--     shown_cancel_key(): how the shortcut for canceling is shown, or nil. note_busy(by): so many more things are being done, or fewer, for which the program goes on
--   ConvertingPictures:
--     start_converting(images, how, from, told): images: those that image.batch_conversion found. from: the window that says how far it is. told: with the change, or nil; what to say to the person; and those that failed
--     stop_converting(from) -> whether anything was being converted that was started in that window
--: local converting = require("image.batch_conversion")
local doing = require("pdog.undoable_actions")
local picture_formats = require("pdog.image_formats")
local results = require("results")
local thing_windows = require("pdog.resource_window")
local way = require("pdog.viewer")

local M = {}

--: local Own = thing_windows.ResourceWindow
--: local ImageToConvert = converting.ImageToConvert
--: ConvertingPicturesOptions = { image_converting = converting.BatchConverter, note_written = Function({ String, List(way.Brought), doing.Done }, {}), path_address = Function({ String }, { String }), shown_cancel_key = Function({}, { Optional(String) }), note_busy = Function({ Number }, {}),
--:   now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(ConvertingPicturesOptions, results.EventLoop)
--: RunningConversion = { for_window = Own, stop_running = Function({}, {}) }
--: ConvertedMany = Function({ Optional(way.Change), String, List(converting.ConversionOutcome) }, {})
--: ConvertingPictures = { start_converting = Function({ List(ImageToConvert), picture_formats.ImageFormatOptions, Own, ConvertedMany }, {}), stop_converting = Function({ Own }, { Boolean }) }

local PROGRESS_MS = 500
-- So many kinds of loss are said at the end.
local MOST_LOSSES = 3

local function count_text(count, one, many)
	--: is(count, Number); is(one, String); is(many, String)
	--: returns(String)
	return count .. " " .. (count == 1 and one or many)
end
local function pictures_text(count)
	--: is(count, Number)
	--: returns(String)
	return count_text(count, "image", "images")
end

function M.new(o)
	--: is(o, ConvertingPicturesOptions)
	--: returns(ConvertingPictures)
	local all_working = {} --: is(all_working, List(RunningConversion))

	local function convert(all, how, from, told)
		--: is(all, List(ImageToConvert)); is(how, picture_formats.ImageFormatOptions); is(from, Own); is(told, ConvertedMany)
		--: returns()
		local copies, failed, losses, lost_counts = {}, {}, {}, {} --: is(copies, List(way.Brought)); is(failed, List(converting.ConversionOutcome)); is(losses, List(String)); is(lost_counts, Map(String, Number))
		local is_over, is_stopped, done_count = false, false, 0
		o.note_busy(1)
		local stop = nil --: is(stop, Optional(Function({}, {})))
		local working = { for_window = from, stop_running = function()
			is_stopped = true
			if stop then stop() end
		end } --: is(working, RunningConversion)
		all_working[#all_working + 1] = working
		local function show()
			--: returns()
			if is_over then return end
			local key = o.shown_cancel_key()
			from.show_message(is_stopped and "Stopping…" or ("Converting: %d of %d…"):format(done_count, #all) .. (key and " To stop, press " .. key .. "." or ""))
			o.schedule(show, o.now_ms() + PROGRESS_MS)
		end
		o.schedule(show, o.now_ms() + PROGRESS_MS)
		stop = o.image_converting.convert_images(all, how, function(outcome)
			done_count = done_count + 1
			local original, copy = outcome.original_image, outcome.converted_copy
			if copy.error_message then
				failed[#failed + 1] = outcome
				return
			end
			copies[#copies + 1] = { folder_at = o.path_address(original.copy_folder), name = copy.final_name or original.copy_name }
			for line in (copy.data_loss_message or ""):gmatch("[^\n]+") do
				if not lost_counts[line] then losses[#losses + 1] = line end
				lost_counts[line] = (lost_counts[line] or 0) + 1
			end
		end, function()
			local function finish(change)
				--: is(change, Optional(way.Change))
				--: returns()
				is_over = true
				o.note_busy(-1)
				for i, one in ipairs(all_working) do if one == working then table.remove(all_working, i) break end end
				local parts = {} --: is(parts, List(String))
				if is_stopped then parts[1] = ("Stopped: %d of %d converted."):format(#copies, #all)
				elseif #losses > 0 or #failed > 0 then parts[1] = #copies == 0 and "Nothing was converted." or "Converted " .. pictures_text(#copies) .. " to " .. picture_formats.label({ format = how.format }) .. "." end
				for i, line in ipairs(losses) do
					if i > MOST_LOSSES then break end
					parts[#parts + 1] = (#all > 1 and pictures_text(lost_counts[line] or 0) .. ": " or "") .. line
				end
				if not change and #parts == 0 then parts[1] = "Nothing was converted." end
				told(change, table.concat(parts, " "), failed)
			end
			if #copies == 0 then return finish(nil) end
			local only = #copies == 1 and copies[1]
			o.note_written("convert " .. (only and "to “" .. only.name .. "”" or pictures_text(#copies) .. " to " .. picture_formats.label({ format = how.format })), copies, function(change) finish(change) end)
		end)
	end

	local function stop(from)
		--: is(from, Own)
		--: returns(Boolean)
		local is_any = false
		for i = #all_working, 1, -1 do
			local one = all_working[i]
			if one and one.for_window == from then
				one.stop_running()
				is_any = true
			end
		end
		return is_any
	end
	return { start_converting = convert, stop_converting = stop }
end

return M
