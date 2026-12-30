-- Opens pictures with ImageMagick 7: also SVG, and with what the file says of itself.
--
--   magick_opener(workshop, memory) -> a PictureOpener (media.open_media). workshop: media.media_tool_sandbox's, with the program `magick`
--   The program has to be shut in (linux.commands), as a file can be from anybody: it gets that one file and no network, so an SVG that names others shows nothing there
local films = require("media.videos")
local files = require("files.file")
local images = require("media.pixel_buffer")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local opening = require("media.open_media")
local pictures = require("media.images")
local profiles = require("media.embedded_profiles")
local recognizing = require("media.format_detection")
local results = require("results")
local workshops = require("media.media_tool_sandbox")

--: Arguments = List(magick.OfMagick)
-- seconds: how long this one is seen, or 0 if there's only one
--: Shown = { format = String, width = Number, height = Number, seconds = Number, orientation = String }

local command = magick.itself
-- As they are written: turned by a quarter, some also as in a mirror.
local TURNED = { LeftTop = true, RightTop = true, RightBottom = true, LeftBottom = true } --: is(TURNED, Set(String))
-- What it tells of these, but what comes from itself.
local OWN = { exif = true, iptc = true } --: is(OWN, Set(String))

-- "exif:Model=X" and "comment=Y". A value can have several lines.
local function about_of(text)
	--: is(text, String)
	--: returns(films.About)
	local about, last = {}, nil
	--: is(about, films.About)
	--: is(last, Optional(String))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local from, name, value = line:match("^(%a[%w-]*):([^=]*)=(.*)$")
		if not from then
			local alone, its = line:match("^(%a[%w-]*)=(.*)$")
			from, name, value = "", alone, its
		end
		if name and value then
			last = (OWN[from or ""] or from == "") and name:lower() or nil
			if last then about[last] = value end
		elseif last and line ~= "" then about[last] = (about[last] or "") .. "\n" .. line end
	end
	return about
end

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)

	-- changes_colors: from what its profile says to sRGB
	local function given(kind, content, all, width, height, changes_colors)
		--: is(kind, String)
		--: is(content, String)
		--: is(all, List(Shown))
		--: is(width, Number)
		--: is(height, Number)
		--: is(changes_colors, Boolean)
		--: returns(pictures.Picture)
		local inputs, sum = { { ending = "picture", content = content } }, 0
		--: is(inputs, List(workshops.Input))
		if changes_colors then inputs[2] = { ending = "icc", content = profiles.srgb() } end
		for _, one in ipairs(all) do sum = sum + one.seconds end
		return { discriminator = "given", source = { width_px = width, height_px = height, seconds = #all > 1 and sum or nil, read = function(at, told)
			local number, start = 0, 0
			for i, one in ipairs(all) do
				if at >= start then number = i - 1 end
				start = start + one.seconds
			end
			return workshops.work(workshop, inputs, function(bench)
				local list = { command.raw(kind .. ":" .. (bench.names[1] or "")) } --: is(list, Arguments)
				-- Those of an animation can be only what changed since the one before.
				if #all > 1 then for _, one in ipairs({ command.coalesce(), command.raw("("), command.clone(("%d"):format(number)), command.raw(")"), command.delete(("0-%d"):format(#all - 1)) }) do list[#list + 1] = one end end
				if changes_colors then list[#list + 1] = command.raw("-profile") list[#list + 1] = command.raw(bench.names[2] or "") end
				for _, one in ipairs({ command.auto_orient(), command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") }) do list[#list + 1] = one end
				bench.run(command.call(list), nil, function(output)
					local image = images.of_text(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height }, output)
					bench.tell(image and results.success(image) or results.failed("ImageMagick gave a picture of another size"))
				end)
			end, told)
		end } }
	end

	return { open = function(file, told)
		--: is(file, files.File)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(file.read(function(read)
			if read.discriminator ~= "done" then return told(read) end
			local content = read.value
			local known = recognizing.picture(content:sub(1, recognizing.MOST_BYTES))
			if not known then return told(results.failed("this is no picture, or none of a format that is known here")) end
			local kind = known
			steps.set_current_operation(workshops.work(workshop, { { ending = "picture", content = content } }, function(bench)
				-- It would find out by itself, but take a script for one, too.
				local name = kind .. ":" .. (bench.names[1] or "")
				bench.run(command.call({ command.raw(name), command.format("%m\n%w\n%h\n%W\n%H\n%T\n%[orientation]\n"), command.raw("info:-") }), nil, function(output)
					local all = {} --: is(all, List(Shown))
					for format, width, height, wide, high, hundredths, orientation in output:gmatch("([^\n]+)\n(%d+)\n(%d+)\n(%d+)\n(%d+)\n(%d+)\n([^\n]*)\n") do
						-- What changed can be smaller than the whole.
						if tonumber(hundredths) ~= 0 then width, height = wide, high end
						all[#all + 1] = { format = format, width = tonumber(width) or 0, height = tonumber(height) or 0, seconds = (tonumber(hundredths) or 0) / 100, orientation = orientation }
					end
					local first = all[1]
					if not first then return bench.tell(results.failed("this is no picture")) end
					bench.run(command.call({ command.raw(name .. "[0]"), command.format("%[profile:icc]\n%[EXIF:*]%[*]"), command.raw("info:-") }), nil, function(said)
						local described, rest = said:match("^([^\n]*)\n(.*)$")
						local losses, about = {}, about_of(rest or "")
						--: is(losses, List(results.DataLoss))
						if (not described or described == "") and (first.format == "AVIF" or first.format == "HEIC") then losses[1] = { lost_item_description = "what its colors mean, if it says so without a profile", reason = "ImageMagick doesn't tell, and takes them for sRGB" } end
						local width, height = first.width, first.height
						if TURNED[first.orientation] then width, height = height, width end
						local function look_for_exif(profile)
							--: is(profile, Optional(String))
							--: returns()
							local is_usable = profile ~= nil and profiles.is_usable(profile)
							if profile and not is_usable then losses[#losses + 1] = { lost_item_description = "what its colors mean", reason = "its profile isn't one that is known here. They are taken for sRGB" } end
							local picture = first.format == "SVG" and { discriminator = "SVG", content = content, width_px = width, height_px = height } or given(kind, content, all, width, height, is_usable) --: is(picture, pictures.Picture)
							local function tell(exif)
								--: is(exif, Optional(String))
								--: returns()
								local opened = { picture = picture, icc_profile = profile, exif = exif, about = about, close = function() end } --: is(opened, opening.OpenedPicture)
								bench.tell(results.success_with_data_losses(opened, losses))
							end
							if not ("\n" .. (rest or "")):find("\nexif:") then return tell(nil) end
							bench.run(command.call({ command.raw(name .. "[0]"), command.raw("exif:-") }), nil, function(exif) tell(profiles.turned_right((exif:gsub("^Exif%z%z", "")))) end)
						end
						if not described or described == "" then return look_for_exif(nil) end
						bench.run(command.call({ command.raw(name .. "[0]"), command.raw("icc:-") }), nil, function(profile) look_for_exif(profile) end)
					end)
				end)
			end, told))
		end))
		return steps.operation
	end }
end
