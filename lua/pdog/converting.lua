-- "Convert…" for pictures in a list or a folder: says what will be done, converts them, and says at the end which couldn't be (docs/converting.md, "Many at once").
--
--   converting.new(options) -> ConvertingPictures. options:
--     image_converting: picture.converting's. window_options: those of pdog.confirm, asked for when a window is opened. note_written(text, copies, told): pdog.doing's note_files_written. path_address(path): of what is there. open_path(path): in a window
--     shown_cancel_key(): how the shortcut for canceling is shown, or nil. note_busy(by): so many more things are being done, or fewer, for which the program goes on
--   ConvertingPictures:
--     start_converting(paths, elsewhere, how, from, asks_dimensions, told): paths: of files and folders on this computer. elsewhere: names of what isn't on its disk. asks_dimensions: the window comes also for a single picture, with the width and height unfolded. told: with the change, or why there is none
--     ask_copy_dimensions(how, width, height, hear): how wide and high a copy of an open picture of this width and height gets. hear: with `how` and the answer; not called if it's given up
--     stop_converting(from) -> whether anything was being converted that was started in that window
local changes = require("things.changes")
local confirm = require("pdog.confirm")
local converting = require("picture.converting")
local converting_windows = require("pdog.converting_window")
local dimension_fields = require("pdog.dimension_fields")
local dimension_sorting = require("pdog.dimension_sorting")
local doing = require("pdog.doing")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local picture_formats = require("pdog.picture_formats")
local resizing = require("picture.resizing")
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
--: ConvertingPictures = { start_converting = Function({ List(String), List(String), picture_formats.How, Own, Boolean, doing.Done }, {}), ask_copy_dimensions = way.AskDimensions, stop_converting = Function({ Own }, { Boolean }) }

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
local function with_dimensions(how, wanted)
	--: is(how, picture_formats.How); is(wanted, Optional(resizing.WantedDimensions))
	--: returns(picture_formats.How)
	return { format = how.format, step = how.step, most_bytes = how.most_bytes, number = how.number, wanted_dimensions = wanted }
end

-- The width and height in a window, with what they mean for the pictures it's about.
--   chosen_how() -> all that's wanted, or nil while what's typed can't be used. sorted_images() -> what that means for them. is_undecided() -> whether it must be chosen first what gives. show_dimensions(children, look, kept): adds the choices. forget_sorting(): there are other pictures now
--: ChosenDimensions = { chosen_how = Function({}, { Optional(picture_formats.How) }), sorted_images = Function({}, { dimension_sorting.ImagesByDimensions }), is_undecided = Function({}, { Boolean }), show_dimensions = Function({ List(things.Thing), looks.Sheet, keeping.Kept }, {}), forget_sorting = Function({}, {}) }
local function new_dimensions(now_ms, how, is_unfolded, found, changed)
	--: is(now_ms, Function({}, { Number })); is(how, picture_formats.How); is(is_unfolded, Boolean); is(found, Function({}, { List(ImageToConvert) })); is(changed, Function({}, {}))
	--: returns(ChosenDimensions)
	local is_open, sorted = is_unfolded or how.wanted_dimensions ~= nil, nil --: is(sorted, Optional(dimension_sorting.ImagesByDimensions))
	local fields = dimension_fields.new(now_ms, how.wanted_dimensions, function()
		sorted = nil
		changed()
	end)
	local function chosen_how()
		--: returns(Optional(picture_formats.How))
		local wanted, problem = fields.chosen_dimensions()
		if problem then return nil end
		return with_dimensions(how, wanted)
	end
	local function sorted_images()
		--: returns(dimension_sorting.ImagesByDimensions)
		local now = sorted or dimension_sorting.sorted(found(), chosen_how() or with_dimensions(how, nil))
		sorted = now
		return now
	end
	local function needs_decision()
		--: returns(Boolean)
		local wanted, all = fields.chosen_dimensions(), sorted_images()
		return wanted ~= nil and (all.misfit_count > 0 or all.unmeasured_count > 0 and resizing.can_misfit(wanted))
	end
	local function is_undecided()
		--: returns(Boolean)
		local wanted = fields.chosen_dimensions()
		return wanted ~= nil and not wanted.when_misfit and needs_decision()
	end
	local function show_dimensions(children, look, kept)
		--: is(children, List(things.Thing)); is(look, looks.Sheet); is(kept, keeping.Kept)
		--: returns()
		local wanted, problem = fields.chosen_dimensions()
		children[#children + 1] = { kind = "unfold", key = "dimensions", text = "Width and height" .. (problem and "" or ": " .. (wanted and resizing.label(wanted) or "unchanged")), open = is_open, set = function(is_on)
			is_open = is_on
			changed()
		end, inside = { kind = "group", key = "limits", look = look.device, children = is_open and fields.dimension_rows(look, kept) or {} } }
		if problem then
			children[#children + 1] = { kind = "text", key = "problem", live = "status", text = problem }
			return
		end
		local all = sorted_images()
		if needs_decision() then
			local count = all.misfit_count
			local text = count > 0 and pictures_text(count) .. (count == 1 and " doesn't" or " don't") .. " fit this width and height without changing the proportions." or ""
			if all.unmeasured_count > 0 then text = text .. (count > 0 and " " or "") .. "Of " .. pictures_text(all.unmeasured_count) .. " that isn't known before converting." end
			children[#children + 1] = { kind = "text", key = "misfits", live = "status", text = text .. " Choose what to do with those:" }
			for _, one in ipairs(fields.misfit_rows(look)) do children[#children + 1] = one end
		end
		if all.enlarged_count > 0 then children[#children + 1] = { kind = "text", key = "enlarged", text = pictures_text(all.enlarged_count) .. (all.enlarged_count == 1 and " gets" or " get") .. " larger, which adds no detail." } end
	end
	return { chosen_how = chosen_how, sorted_images = sorted_images, is_undecided = is_undecided, show_dimensions = show_dimensions, forget_sorting = function() sorted = nil end }
end
-- Such as "1200 × 800 → 600 × 400 pixels", or nil if it isn't known or decided.
local function dimensions_text(one, how)
	--: is(one, ImageToConvert); is(how, Optional(picture_formats.How))
	--: returns(Optional(String))
	local width, height, wanted = one.image_width, one.image_height, how and how.wanted_dimensions
	if not width or not height then return nil end
	local now = ("%d × %d"):format(width, height)
	local plan = wanted and resizing.plan(wanted, width, height)
	return plan and ("%s → %d × %d pixels"):format(now, plan.result_width, plan.result_height) or now .. " pixels"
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
					start(paths, {}, how, from, false, told)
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

	function start(paths, elsewhere, how, from, asks_dimensions, told)
		--: is(paths, List(String)); is(elsewhere, List(String)); is(how, picture_formats.How); is(from, Own); is(asks_dimensions, Boolean); is(told, doing.Done)
		--: returns()
		local noted, close, stop, is_started = changes.new(), nil, function() end, false --: is(close, Optional(Function({}, {}))); is(stop, Function({}, {}))
		local unfolded = new_unfolded(noted)
		local found, left, others, has_looked, is_deep, trouble = {}, converting_windows.new_reasons(), 0, false, false, nil --: is(found, List(ImageToConvert)); is(trouble, Optional(String))
		local dimensions = new_dimensions(o.now_ms, how, asks_dimensions, function() return found end, function() noted:wrote("all") end)
		-- Those in folders below, as far as they're counted.
		local below_count, below_folders, is_counted = 0, 0, false
		local open_window
		local function go()
			--: returns()
			local all_wanted = dimensions.chosen_how()
			if not all_wanted then return end
			is_started = true
			stop()
			if close then close() end
			convert(dimensions.sorted_images().changed_images, all_wanted, from, told)
		end
		local function look()
			--: returns()
			stop()
			found, left, others, has_looked, trouble = {}, converting_windows.new_reasons(), 0, false, nil
			dimensions.forget_sorting()
			for _, name in ipairs(elsewhere) do left.add_to_reason(name, "Not on this computer's disk.") end
			if not is_deep then below_count, below_folders, is_counted = 0, 0, false end
			noted:wrote("all")
			stop = o.image_converting.look_for_images({ picked_paths = paths, has_subfolders = is_deep, copy_format = how }, { to_convert = function(one)
				found[#found + 1] = one
				noted:wrote("all")
			end, not_convertible = function(path, why)
				left.add_to_reason(path, why)
				noted:wrote("all")
			end, not_images = function(count) others = others + count end, all_found = function()
				has_looked = true
				dimensions.forget_sorting()
				noted:wrote("all")
			end, in_subfolders = function(count, folders)
				below_count, below_folders = count, folders
				noted:wrote("all")
			end, look_ended = function(why)
				trouble = why
				if not is_deep then is_counted = why == nil end
				noted:wrote("all")
				-- A single file has nothing to be asked about.
				if #paths == 1 and #elsewhere == 0 and #found == 1 and not asks_dimensions and paths[1] == (found[1] and found[1].original_path) and not close and #dimensions.sorted_images().changed_images == 1 and not dimensions.is_undecided() then return go() end
				open_window()
			end })
		end
		local function page(look_of, kept)
			--: is(look_of, looks.Sheet); is(kept, keeping.Kept)
			--: returns(List(things.Thing))
			noted:read("all")
			-- While there are more and more of them, they aren't gone through each time.
			local all, not_changed = {}, left --: is(all, List(ImageToConvert))
			local numbered, example = 0, "" --: is(example, String)
			if has_looked then
				local sorted = dimensions.sorted_images()
				all = sorted.changed_images
				if #sorted.left_images > 0 then
					not_changed = converting_windows.new_reasons()
					for _, why in ipairs(left.reason_order) do for _, path in ipairs(left.images_of_reason[why] or {}) do not_changed.add_to_reason(path, why) end end
					for _, one in ipairs(sorted.left_images) do not_changed.add_to_reason(one.left_path, one.left_why) end
				end
				for _, one in ipairs(all) do
					if one.is_copy_numbered then
						numbered = numbered + 1
						if numbered == 1 then example = one.copy_name end
					end
				end
			end
			local children = { { kind = "heading", key = "title", look = look_of.heading, text = "Convert to " .. picture_formats.label(with_dimensions(how, nil)) },
				{ kind = "text", key = "count", live = "status", text = trouble and "Can't look for images: " .. trouble .. "." or not has_looked and "Looking for images… " .. #found .. " so far" or #all == 0 and "No images to convert."
					or pictures_text(#all) .. ". " .. (#all == 1 and "The copy goes beside the original, which stays as it is." or "The copies go beside the originals, which stay as they are.") } } --: is(children, List(things.Thing))
			local function say(key, text)
				--: is(key, String); is(text, String)
				--: returns()
				children[#children + 1] = { kind = "text", key = key, text = text }
			end
			local only = #all == 1 and all[1] or nil
			local only_text = only and dimensions_text(only, dimensions.chosen_how())
			if only_text then say("pixels", only_text) end
			if has_looked and #found > 0 then dimensions.show_dimensions(children, look_of, kept) end
			if has_looked and numbered > 0 then say("numbered", (numbered == 1 and "The name of 1 copy is taken, so it gets a number: “" or "The names of " .. numbered .. " copies are taken, so they get a number, such as “") .. example .. "”.") end
			if has_looked and #all > 0 then say("lacks", picture_formats.lacks(how)) end
			if below_count > 0 then
				children[#children + 1] = { kind = "check", key = "deep", checked = is_deep and "true" or "false", text = "Also " .. pictures_text(below_count) .. " in " .. count_text(below_folders, "folder", "folders") .. " inside" .. (is_counted and "" or " (still counting…)"), set = function(is_on)
					is_deep = is_on
					look()
				end }
			end
			if not_changed.all_images > 0 then
				children[#children + 1] = { kind = "text", key = "left", text = pictures_text(not_changed.all_images) .. " won't be converted:" }
				for _, one in ipairs(converting_windows.reasons(not_changed, look_of, unfolded, nil)) do children[#children + 1] = one end
			end
			if others > 0 and has_looked then children[#children + 1] = { kind = "text", key = "others", look = look_of.about, text = count_text(others, "other file isn't an image.", "other files aren't images.") } end
			children[#children + 1] = { kind = "group", key = "actions", look = look_of.actions, children = {
				{ kind = "button", key = "no", look = look_of.button, text = "Cancel", press = function() if close then close() end end },
				{ kind = "button", key = "yes", look = look_of.button, text = "Convert", off = not has_looked or #all == 0 or not dimensions.chosen_how() or dimensions.is_undecided(), press = go },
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

	local function ask_dimensions(how, width, height, hear)
		--: is(how, picture_formats.How); is(width, Number); is(height, Number); is(hear, Function({ picture_formats.How }, {}))
		--: returns()
		local noted, close = changes.new(), nil --: is(close, Optional(Function({}, {})))
		local one = { original_path = "", copy_folder = "", copy_name = "", is_copy_numbered = false, image_pixels = nil, image_width = width, image_height = height, is_already_so = false } --: is(one, ImageToConvert)
		local dimensions = new_dimensions(o.now_ms, how, true, function() return { one } end, function() noted:wrote("all") end)
		local why = nil --: is(why, Optional(String))
		close, why = converting_windows.open(o.window_options(), "Convert", function(look, kept)
			noted:read("all")
			local all_wanted, left = dimensions.chosen_how(), dimensions.sorted_images().left_images[1]
			local children = { { kind = "heading", key = "title", look = look.heading, text = "Convert to " .. picture_formats.label(with_dimensions(how, nil)) },
				{ kind = "text", key = "pixels", live = "status", text = left and left.left_why or dimensions_text(one, all_wanted) or "" } } --: is(children, List(things.Thing))
			dimensions.show_dimensions(children, look, kept)
			children[#children + 1] = { kind = "group", key = "actions", look = look.actions, children = {
				{ kind = "button", key = "no", look = look.button, text = "Cancel", press = function() if close then close() end end },
				{ kind = "button", key = "yes", look = look.button, text = "Convert", off = not all_wanted or left ~= nil or dimensions.is_undecided(), press = function()
					if close then close() end
					if all_wanted then hear(all_wanted) end
				end },
			} }
			return children
		end, function() end)
		if not close then o.log_problem(why or "") end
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
	return { start_converting = start, ask_copy_dimensions = function(how, width, height, hear) ask_dimensions(how, width, height, hear) end, stop_converting = stop }
end

return M
