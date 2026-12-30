-- "Convert…" for pictures in a list or a folder: says what will be done, converts them, and says at the end which couldn't be (docs/converting.md, "Many at once").
--
--   converting.new(options) -> ConvertingPictures. options:
--     image_converting: picture.converting's. window_options: those of pdog.confirm, asked for when a window is opened. note_written(text, copies, told): pdog.doing's note_files_written. path_address(path): of what is there. open_path(path): in a window
--     shown_cancel_key(): how the shortcut for canceling is shown, or nil. note_busy(by): so many more things are being done, or fewer, for which the program goes on
--   ConvertingPictures:
--     start_converting(paths, elsewhere, how, from, told): paths: of files and folders on this computer. elsewhere: names of what isn't on its disk. told: with the change, or why there is none
--     stop_converting(from) -> whether anything was being converted that was started in that window
local changes = require("things.changes")
local confirm = require("pdog.confirm")
local converting = require("picture.converting")
local converting_windows = require("pdog.converting_window")
local doing = require("pdog.doing")
local looks = require("ui.looks")
local picture_formats = require("pdog.picture_formats")
local results = require("results")
local things = require("ui.things")
local thing_windows = require("pdog.thing_window")
local way = require("pdog.way")

local M = {}

--: local Own = thing_windows.Own
--: local ImageToConvert = converting.ImageToConvert
--: ConvertingPicturesOptions = { image_converting = converting.ManyConverting, window_options = Function({}, { confirm.Options }), note_written = Function({ String, List(way.Brought), doing.Done }, {}), path_address = Function({ String }, { String }), open_path = Function({ String }, {}), shown_cancel_key = Function({}, { Optional(String) }), note_busy = Function({ Number }, {}),
--:   now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log_problem = Function({ String }, {}) }
--: extends(ConvertingPicturesOptions, results.Tools)
--: RunningConversion = { for_window = Own, stop_running = Function({}, {}) }
--: ConvertingPictures = { start_converting = Function({ List(String), List(String), picture_formats.How, Own, doing.Done }, {}), stop_converting = Function({ Own }, { Boolean }) }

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
	local start

	local function new_unfolded(noted)
		--: is(noted, changes.Changes)
		--: returns(converting_windows.UnfoldedReasons)
		local open = {} --: is(open, Set(String))
		return { is_unfolded = function(why) return open[why] == true end, set_unfolded = function(why, is_open)
			open[why] = is_open or nil
			noted:wrote("all")
		end }
	end

	-- What couldn't be converted, to be looked at or tried again.
	local function show_failed(failed, made_count, how, from, told)
		--: is(failed, converting_windows.ImagesByReason); is(made_count, Number); is(how, picture_formats.How); is(from, Own); is(told, doing.Done)
		--: returns()
		local noted, close = changes.new(), nil --: is(close, Optional(Function({}, {})))
		local unfolded = new_unfolded(noted)
		local first = failed.reason_order[1]
		if first and #failed.reason_order == 1 then unfolded.set_unfolded(first, true) end
		local why = nil --: is(why, Optional(String))
		close, why = converting_windows.open(o.window_options(), "Not converted", function(look)
			noted:read("all")
			local children = { { kind = "heading", key = "title", look = look.heading, text = pictures_text(failed.all_images) .. " not converted" },
				{ kind = "text", key = "made", look = look.about, text = (made_count > 0 and pictures_text(made_count) .. " converted. " or "") .. "The originals are unchanged." } } --: is(children, List(things.Thing))
			for _, one in ipairs(converting_windows.reasons(failed, look, unfolded, o.open_path)) do children[#children + 1] = one end
			children[#children + 1] = { kind = "group", key = "actions", look = look.actions, children = {
				{ kind = "button", key = "close", look = look.button, text = "Close", press = function() if close then close() end end },
				{ kind = "button", key = "again", look = look.button, text = "Try again", press = function()
					local paths = {} --: is(paths, List(String))
					for _, reason in ipairs(failed.reason_order) do for _, path in ipairs(failed.images_of_reason[reason] or {}) do paths[#paths + 1] = path end end
					if close then close() end
					start(paths, {}, how, from, told)
				end },
			} }
			return children
		end, function() end)
		if not close then o.log_problem(why or "") end
	end

	local function convert(all, how, from, told)
		--: is(all, List(ImageToConvert)); is(how, picture_formats.How); is(from, Own); is(told, doing.Done)
		--: returns()
		local copies, failed, losses, lost_counts = {}, converting_windows.new_reasons(), {}, {} --: is(copies, List(way.Brought)); is(losses, List(String)); is(lost_counts, Map(String, Number))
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
			from.say(is_stopped and "Stopping…" or ("Converting: %d of %d…"):format(done_count, #all) .. (key and " To stop, press " .. key .. "." or ""))
			o.wake(show, o.now_ms() + PROGRESS_MS)
		end
		o.wake(show, o.now_ms() + PROGRESS_MS)
		stop = o.image_converting.convert_images(all, how, function(outcome)
			done_count = done_count + 1
			local original, copy = outcome.converted_image, outcome.converted_copy
			local why = copy.failed_why
			if why then return failed.add_to_reason(original.original_path, why) end
			copies[#copies + 1] = { folder_at = o.path_address(original.copy_folder), name = copy.written_name or original.copy_name }
			for line in (copy.copy_lacks or ""):gmatch("[^\n]+") do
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
				elseif #losses > 0 or failed.all_images > 0 then parts[1] = #copies == 0 and "Nothing was converted." or "Converted " .. pictures_text(#copies) .. " to " .. picture_formats.label({ format = how.format }) .. "." end
				for i, line in ipairs(losses) do
					if i > MOST_LOSSES then break end
					parts[#parts + 1] = (#all > 1 and pictures_text(lost_counts[line] or 0) .. ": " or "") .. line
				end
				if not change and #parts == 0 then parts[1] = "Nothing was converted." end
				told(change, table.concat(parts, " "))
				if failed.all_images > 0 then show_failed(failed, #copies, how, from, told) end
			end
			if #copies == 0 then return finish(nil) end
			local only = #copies == 1 and copies[1]
			o.note_written("convert " .. (only and "to “" .. only.name .. "”" or pictures_text(#copies) .. " to " .. picture_formats.label({ format = how.format })), copies, function(change) finish(change) end)
		end)
	end

	function start(paths, elsewhere, how, from, told)
		--: is(paths, List(String)); is(elsewhere, List(String)); is(how, picture_formats.How); is(from, Own); is(told, doing.Done)
		--: returns()
		local noted, close, stop, is_started = changes.new(), nil, function() end, false --: is(close, Optional(Function({}, {}))); is(stop, Function({}, {}))
		local unfolded = new_unfolded(noted)
		local found, left, others, numbered, example, has_looked, is_deep, trouble = {}, converting_windows.new_reasons(), 0, 0, "", false, false, nil --: is(found, List(ImageToConvert)); is(trouble, Optional(String)); is(example, String)
		-- Those in folders below, as far as they're counted.
		local below_count, below_folders, is_counted = 0, 0, false
		local open_window
		local function go()
			--: returns()
			is_started = true
			stop()
			if close then close() end
			convert(found, how, from, told)
		end
		local function look()
			--: returns()
			stop()
			found, left, others, numbered, has_looked, trouble = {}, converting_windows.new_reasons(), 0, 0, false, nil
			for _, name in ipairs(elsewhere) do left.add_to_reason(name, "Not on this computer's disk.") end
			if not is_deep then below_count, below_folders, is_counted = 0, 0, false end
			noted:wrote("all")
			stop = o.image_converting.look_for_images({ picked_paths = paths, has_subfolders = is_deep, copy_format = how }, { to_convert = function(one)
				found[#found + 1] = one
				if one.is_copy_numbered then
					numbered = numbered + 1
					if numbered == 1 then example = one.copy_name end
				end
				noted:wrote("all")
			end, not_convertible = function(path, why)
				left.add_to_reason(path, why)
				noted:wrote("all")
			end, not_images = function(count) others = others + count end, all_found = function()
				has_looked = true
				noted:wrote("all")
			end, in_subfolders = function(count, folders)
				below_count, below_folders = count, folders
				noted:wrote("all")
			end, look_ended = function(why)
				trouble = why
				if not is_deep then is_counted = why == nil end
				noted:wrote("all")
				-- A single file has nothing to be asked about.
				if #paths == 1 and #elsewhere == 0 and #found == 1 and paths[1] == (found[1] and found[1].original_path) and not close then return go() end
				open_window()
			end })
		end
		local function page(look_of)
			--: is(look_of, looks.Sheet)
			--: returns(List(things.Thing))
			noted:read("all")
			local children = { { kind = "heading", key = "title", look = look_of.heading, text = "Convert to " .. picture_formats.label(how) },
				{ kind = "text", key = "count", live = "status", text = trouble and "Can't look for images: " .. trouble .. "." or not has_looked and "Looking for images… " .. #found .. " so far" or #found == 0 and "No images to convert."
					or pictures_text(#found) .. ". " .. (#found == 1 and "The copy goes beside the original, which stays as it is." or "The copies go beside the originals, which stay as they are.") } } --: is(children, List(things.Thing))
			local function say(key, text)
				--: is(key, String); is(text, String)
				--: returns()
				children[#children + 1] = { kind = "text", key = key, text = text }
			end
			if has_looked and numbered > 0 then say("numbered", (numbered == 1 and "The name of 1 copy is taken, so it gets a number: “" or "The names of " .. numbered .. " copies are taken, so they get a number, such as “") .. example .. "”.") end
			if has_looked and #found > 0 then say("lacks", picture_formats.lacks(how)) end
			if below_count > 0 then
				children[#children + 1] = { kind = "check", key = "deep", checked = is_deep and "true" or "false", text = "Also " .. pictures_text(below_count) .. " in " .. count_text(below_folders, "folder", "folders") .. " inside" .. (is_counted and "" or " (still counting…)"), set = function(is_on)
					is_deep = is_on
					look()
				end }
			end
			if left.all_images > 0 then
				children[#children + 1] = { kind = "text", key = "left", text = pictures_text(left.all_images) .. " won't be converted:" }
				for _, one in ipairs(converting_windows.reasons(left, look_of, unfolded, nil)) do children[#children + 1] = one end
			end
			if others > 0 and has_looked then children[#children + 1] = { kind = "text", key = "others", look = look_of.about, text = count_text(others, "other file isn't an image.", "other files aren't images.") } end
			children[#children + 1] = { kind = "group", key = "actions", look = look_of.actions, children = {
				{ kind = "button", key = "no", look = look_of.button, text = "Cancel", press = function() if close then close() end end },
				{ kind = "button", key = "yes", look = look_of.button, text = "Convert", off = not has_looked or #found == 0, press = go },
			} }
			return children
		end
		function open_window()
			--: returns()
			if close or is_started then return end
			local why = nil --: is(why, Optional(String))
			close, why = converting_windows.open(o.window_options(), "Convert", page, function()
				if not is_started then
					is_started = true
					stop()
				end
			end)
			if not close then
				stop()
				told(nil, why or "")
			end
		end
		look()
		-- What takes longer than this is shown while it's being looked for.
		o.wake(function() open_window() end, o.now_ms() + PROGRESS_MS)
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
	return { start_converting = start, stop_converting = stop }
end

return M
