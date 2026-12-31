-- Opens images with ImageMagick 7, including SVG and metadata.
--
-- The program has to be sandboxed (linux.commands), because the files can come from anybody. It gets this file alone and no network access,
-- so an SVG can't load other files.
local videos = require("media.videos")
local files = require("files.file")
local pixel_buffer = require("media.pixel_buffer")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local open_media = require("media.open_media")
local images = require("media.images")
local embedded_profiles = require("media.embedded_profiles")
local format_detection = require("media.format_detection")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

--: Arguments = List(magick.OfMagick)
-- duration_seconds: 0 if the file isn't animated.
--: MagickFrame = { format = String, width_px = Number, height_px = Number, duration_seconds = Number, orientation = String }

local command = magick.itself
-- The orientations that swap width and height, some of them mirrored. They're ImageMagick's names.
local QUARTER_TURN_ORIENTATIONS = { LeftTop = true, RightTop = true, RightBottom = true, LeftBottom = true } --: is(QUARTER_TURN_ORIENTATIONS, Set(String))
-- The prefixes of properties that come from the file. ImageMagick adds the others.
local KEPT_PREFIXES = { exif = true, iptc = true } --: is(KEPT_PREFIXES, Set(String))

-- Parses lines such as "exif:Model=X" and "comment=Y". A value can have several lines.
local function parse_metadata_tags(text)
	--: is(text, String)
	--: returns(videos.MetadataTags)
	local metadata_tags, last_name = {}, nil
	--: is(metadata_tags, videos.MetadataTags)
	--: is(last_name, Optional(String))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local prefix, input_name, value = line:match("^(%a[%w-]*):([^=]*)=(.*)$")
		if not prefix then
			local unprefixed_name, unprefixed_value = line:match("^(%a[%w-]*)=(.*)$")
			prefix, input_name, value = "", unprefixed_name, unprefixed_value
		end
		if input_name and value then
			last_name = (KEPT_PREFIXES[prefix or ""] or prefix == "") and input_name:lower() or nil
			if last_name then metadata_tags[last_name] = value end
		elseif last_name and line ~= "" then metadata_tags[last_name] = (metadata_tags[last_name] or "") .. "\n" .. line end
	end
	return metadata_tags
end

-- tool_sandbox: with the program magick.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(open_media.ImageOpener)

	-- converts_colors: whether to convert from the color profile of the file to sRGB.
	local function create_image(format_name, content, magick_frames, width, height, converts_colors)
		--: is(format_name, String)
		--: is(content, String)
		--: is(magick_frames, List(MagickFrame))
		--: is(width, Number)
		--: is(height, Number)
		--: is(converts_colors, Boolean)
		--: returns(images.ImageComposition)
		local inputs, total_seconds = { { file_extension = "picture", content = content } }, 0
		--: is(inputs, List(media_tool_sandbox.ToolInput))
		if converts_colors then inputs[2] = { file_extension = "icc", content = embedded_profiles.create_srgb_profile() } end
		for _, magick_frame in ipairs(magick_frames) do total_seconds = total_seconds + magick_frame.duration_seconds end
		return { discriminator = "source", source = { width_px = width, height_px = height, duration_seconds = #magick_frames > 1 and total_seconds or nil, read_image = function(position_seconds, callback)
			local frame_index, start_seconds = 0, 0
			for i, magick_frame in ipairs(magick_frames) do
				if position_seconds >= start_seconds then frame_index = i - 1 end
				start_seconds = start_seconds + magick_frame.duration_seconds
			end
			return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, inputs, function(session)
				local call_arguments = { command.raw(format_name .. ":" .. (session.input_names[1] or "")) } --: is(call_arguments, Arguments)
				-- The frames of an animation can contain only what changed since the previous one.
				if #magick_frames > 1 then for _, call_argument in ipairs({ command.coalesce(), command.raw("("), command.clone(("%d"):format(frame_index)), command.raw(")"), command.delete(("0-%d"):format(#magick_frames - 1)) }) do call_arguments[#call_arguments + 1] = call_argument end end
				if converts_colors then call_arguments[#call_arguments + 1] = command.raw("-profile") call_arguments[#call_arguments + 1] = command.raw(session.input_names[2] or "") end
				for _, call_argument in ipairs({ command.auto_orient(), command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") }) do call_arguments[#call_arguments + 1] = call_argument end
				session.run_tool(command.call(call_arguments), nil, function(output)
					local image = pixel_buffer.image_from_rgba16_bytes(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height }, output)
					session.finish(image and results.success(image) or results.failed("ImageMagick gave a picture of another size"))
				end)
			end, callback)
		end } }
	end

	return { open_image = function(file, callback)
		--: is(file, files.File)
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(file.read(function(read_result)
			if read_result.discriminator ~= "done" then return callback(read_result) end
			local content = read_result.value
			local detected_format = format_detection.detect_image_format(content:sub(1, format_detection.MAX_BYTES))
			if not detected_format then return callback(results.failed("this is no picture, or none of a format that is known here")) end
			local format_name = detected_format
			operation_sequence.set_current_operation(media_tool_sandbox.run_in_temporary_folder(tool_sandbox, { { file_extension = "picture", content = content } }, function(session)
				-- ImageMagick would detect the format itself, but it also accepts scripts.
				local input_name = format_name .. ":" .. (session.input_names[1] or "")
				session.run_tool(command.call({ command.raw(input_name), command.format("%m\n%w\n%h\n%W\n%H\n%T\n%[orientation]\n"), command.raw("info:-") }), nil, function(output)
					local magick_frames = {} --: is(magick_frames, List(MagickFrame))
					for format, width, height, canvas_width, canvas_height, hundredths, orientation in output:gmatch("([^\n]+)\n(%d+)\n(%d+)\n(%d+)\n(%d+)\n(%d+)\n([^\n]*)\n") do
						-- A frame of an animation can be smaller than the canvas.
						if tonumber(hundredths) ~= 0 then width, height = canvas_width, canvas_height end
						magick_frames[#magick_frames + 1] = { format = format, width_px = tonumber(width) or 0, height_px = tonumber(height) or 0, duration_seconds = (tonumber(hundredths) or 0) / 100, orientation = orientation }
					end
					local first_frame = magick_frames[1]
					if not first_frame then return session.finish(results.failed("this is no picture")) end
					session.run_tool(command.call({ command.raw(input_name .. "[0]"), command.format("%[profile:icc]\n%[EXIF:*]%[*]"), command.raw("info:-") }), nil, function(properties)
						local profile_description, tag_text = properties:match("^([^\n]*)\n(.*)$")
						local losses, metadata_tags = {}, parse_metadata_tags(tag_text or "")
						--: is(losses, List(results.DataLoss))
						if (not profile_description or profile_description == "") and (first_frame.format == "AVIF" or first_frame.format == "HEIC") then losses[1] = { lost_item_description = "what its colors mean, if it says so without a profile", reason = "ImageMagick doesn't tell, and takes them for sRGB" } end
						local width, height = first_frame.width_px, first_frame.height_px
						if QUARTER_TURN_ORIENTATIONS[first_frame.orientation] then width, height = height, width end
						local function read_exif(profile)
							--: is(profile, Optional(String))
							--: returns()
							local is_usable = profile ~= nil and embedded_profiles.is_image_profile(profile)
							if profile and not is_usable then losses[#losses + 1] = { lost_item_description = "what its colors mean", reason = "its profile isn't one that is known here. They are taken for sRGB" } end
							local image = first_frame.format == "SVG" and { discriminator = "SVG", content = content, width_px = width, height_px = height } or create_image(format_name, content, magick_frames, width, height, is_usable) --: is(image, images.ImageComposition)
							local function finish(exif)
								--: is(exif, Optional(String))
								--: returns()
								local opened_image = { image = image, icc_profile = profile, exif = exif, metadata_tags = metadata_tags, close = function() end } --: is(opened_image, open_media.OpenedImageComposition)
								session.finish(results.success_with_data_losses(opened_image, losses))
							end
							if not ("\n" .. (tag_text or "")):find("\nexif:") then return finish(nil) end
							session.run_tool(command.call({ command.raw(input_name .. "[0]"), command.raw("exif:-") }), nil, function(exif) finish(embedded_profiles.reset_exif_orientation((exif:gsub("^Exif%z%z", "")))) end)
						end
						if not profile_description or profile_description == "" then return read_exif(nil) end
						session.run_tool(command.call({ command.raw(input_name .. "[0]"), command.raw("icc:-") }), nil, function(profile) read_exif(profile) end)
					end)
				end)
			end, callback))
		end))
		return operation_sequence.operation
	end }
end
