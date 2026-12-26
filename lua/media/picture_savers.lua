-- Saves pictures with ImageMagick 7 or with FFmpeg.
--
--   picture_savers.with_imagemagick(workshop, memory, finder), picture_savers.with_ffmpeg(workshop, memory, finder) -> a PictureSaver (media.saving). workshop: media.workshop's, with the
--     program. finder: a PictureFinder, which says how alike what was saved is
local ffmpeg = require("commands.made.ffmpeg")
local finding = require("media.finding")
local images = require("media.images")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local results = require("results")
local saving = require("media.saving")
local workshops = require("media.workshop")

local M = {}

--: local Image = images.Image
-- What a program does: percent: nil for exact. about: only what is in `kept`
--: Program = { name = String, formats = List(saving.PictureFormat), kept = Function({ saving.PictureFormat }, { Set(String) }), encode = Function({ Image, saving.HowPicture, Optional(Number), results.Told(String) }, { results.Running }),
--:   decode = Function({ String, saving.PictureFormat, Image, results.Told(Image) }, { results.Running }) }

local JPEG = { name = "JPEG", ending = "jpg", bits = 8, has_opacity = false, can_be_exact = false, can_be_smaller = true } --: is(JPEG, saving.PictureFormat)
local PNG = { name = "PNG", ending = "png", bits = 16, has_opacity = true, can_be_exact = true, can_be_smaller = false } --: is(PNG, saving.PictureFormat)
local WEBP = { name = "WebP", ending = "webp", bits = 8, has_opacity = true, can_be_exact = true, can_be_smaller = true } --: is(WEBP, saving.PictureFormat)
local AVIF = { name = "AVIF", ending = "avif", bits = 8, has_opacity = true, can_be_exact = false, can_be_smaller = true } --: is(AVIF, saving.PictureFormat)
local TIFF = { name = "TIFF", ending = "tiff", bits = 16, has_opacity = true, can_be_exact = true, can_be_smaller = false } --: is(TIFF, saving.PictureFormat)

local function written(memory, image, format) return format.bits == 8 and images.text_of_8_bits(memory, image) or images.text(image) end
--: is_function(written, { memories.Memory, Image, saving.PictureFormat }, { String })

-- As it looks on black.
local function on_black(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	local out, old, count = images.new(memory, image.frame), image.values, image.frame.width_px * image.frame.height_px
	for i = 0, count - 1 do
		local opacity = old:get(i * 4 + 3) / 65535
		for channel = 0, 2 do out.values:set(i * 4 + channel, math.floor(65535 * images.stored(images.light(old:get(i * 4 + channel) / 65535) * opacity) + 0.5)) end
		out.values:set(i * 4 + 3, 65535)
	end
	return out
end
--: is_function(on_black, { memories.Memory, Image }, { Image })

local function saver(tools, memory, finder, program)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	--: is(finder, finding.PictureFinder)
	--: is(program, Program)
	return { name = program.name, formats = program.formats, save = function(image, how, told)
		local format, quality, is_known = how.format, how.quality, false
		for _, one in ipairs(program.formats) do if one.name == format.name then is_known = true end end
		if not is_known then return results.later(tools, told, results.failed(program.name .. " doesn't write " .. format.name .. " here")) end
		if quality.is == "exact" and not format.can_be_exact then return results.later(tools, told, results.failed(format.name .. " can't be exact")) end
		if image.frame.width_px < 1 or image.frame.height_px < 1 then return results.later(tools, told, results.failed("there's nothing to save")) end
		local losses = saving.losses_of(image, how, program.kept(format))
		local shown = format.has_opacity and image or on_black(memory, image)
		local function finish(result)
			--: is(result, results.Result(String))
			if result.is ~= "done" then return told(result) end
			told(results.with_losses(result.value, losses))
		end
		--: is_function(finish, { results.Result(String) }, {})
		if quality.is == "exact" then return program.encode(shown, how, nil, finish) end
		if not format.can_be_smaller then
			local most = quality.is == "at most" and quality.bytes or math.huge
			return program.encode(shown, how, nil, function(result)
				if result.is == "done" and #result.value > most then return told(results.failed(format.name .. " is always exact, and larger than this")) end
				finish(result)
			end)
		end
		return saving.search(quality, function(percent, encoded) return program.encode(shown, how, percent, encoded) end, function(content, judged)
			local steps = results.steps()
			steps.now(program.decode(content, format, shown, function(decoded)
				if decoded.is ~= "done" then return judged(decoded) end
				if steps.is_stopped() then return judged({ is = "stopped" }) end
				steps.now(finder.measure_similarity(shown, decoded.value, judged))
			end))
			return steps.running
		end, finish)
	end }
end
--: is_function(saver, { results.Tools, memories.Memory, finding.PictureFinder, Program }, { saving.PictureSaver })

local function none() return {} end
--: is_function(none, {}, { Set(String) })

function M.with_imagemagick(workshop, memory, finder)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	--: is(finder, finding.PictureFinder)
	local command = magick.itself
	--: Arguments = List(magick.OfMagick)
	-- PNG's own keywords, of its specification's 11.3.3.2, begin with a capital letter.
	local KEYWORDS = { title = "Title", author = "Author", description = "Description", copyright = "Copyright", comment = "Comment" } --: is(KEYWORDS, Map(String, String))
	local program = { name = "ImageMagick", formats = { PNG, WEBP, JPEG, AVIF, TIFF }, kept = function(format)
		local kept = {} --: is(kept, Set(String))
		if format.name == "PNG" then for name in pairs(KEYWORDS) do kept[name] = true end elseif format.name == "JPEG" then kept.comment = true end
		return kept
	end, encode = function(image, how, percent, told)
		return workshops.work(workshop, { { ending = "rgba", content = written(memory, image, how.format) } }, function(bench)
			local format, name = how.format, bench.name(how.format.ending)
			local list = { command.size(("%dx%d"):format(image.frame.width_px, image.frame.height_px)), command.depth(("%d"):format(how.format.bits)), command.endian("LSB"), command.raw("rgba:" .. (bench.names[1] or "")), command.set("colorspace", "sRGB") } --: is(list, Arguments)
			for one, value in pairs(how.about) do
				local keyword = format.name == "PNG" and KEYWORDS[one] or format.name == "JPEG" and one == "comment" and "comment" or nil
				-- A % would be something to fill in.
				if keyword then list[#list + 1] = command.set(keyword, (value:gsub("%%", "%%%%"))) end
			end
			if not format.has_opacity then list[#list + 1] = command.alpha("off") end

			if percent then for _, one in ipairs({ command.quality(("%d"):format(percent)), command.sampling_factor("4:4:4") }) do list[#list + 1] = one end
			elseif format.name == "WebP" then for _, one in ipairs({ command.define("webp:lossless=true"), command.define("webp:exact=true") }) do list[#list + 1] = one end end
			list[#list + 1] = command.raw(name)
			bench.run(command.call(list), nil, function() bench.find(name, function(file) bench.steps.now(file.read(bench.tell)) end) end)
		end, told)
	end, decode = function(content, format, like, told)
		return workshops.work(workshop, { { ending = format.ending, content = content } }, function(bench)
			bench.run(command.call({ command.raw(bench.names[1] or ""), command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") }), nil, function(output)
				local image = images.of_text(memory, like.frame, output)
				bench.tell(image and results.done(image) or results.failed("ImageMagick saved another size"))
			end)
		end, told)
	end } --: is(program, Program)
	return saver(workshop.tools, memory, finder, program)
end
--: is_function(M.with_imagemagick, { workshops.Workshop, memories.Memory, finding.PictureFinder }, { saving.PictureSaver })

function M.with_ffmpeg(workshop, memory, finder)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	--: is(finder, finding.PictureFinder)
	local command = ffmpeg.itself
	--: Options = List(ffmpeg.OfFfmpeg)
	local program = { name = "FFmpeg", formats = { PNG, WEBP, JPEG }, kept = none, encode = function(image, how, percent, told)
		return workshops.work(workshop, { { ending = "rgba", content = written(memory, image, how.format) } }, function(bench)
			local format, name = how.format, bench.name(how.format.ending)
			local list = { command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt(format.bits == 8 and "rgba" or "rgba64le", nil), command.s(("%dx%d"):format(image.frame.width_px, image.frame.height_px), nil), command.i(bench.names[1] or "") } --: is(list, Options)
			local more = {} --: is(more, Options)
			if format.name == "PNG" then more = { command.c("png", "v"), command.pix_fmt("rgba64be", nil) }
			elseif format.name == "JPEG" then
				-- Its numbers go from 1, the best, to 31. The full range of 8 bits, and colors for each pixel, as JPEG files have them.
				more = { command.vf("scale=out_range=pc:out_color_matrix=bt601:flags=accurate_rnd+full_chroma_int"), command.c("mjpeg", "v"), command.pix_fmt("yuvj444p", nil), command.q(("%.3f"):format(1 + (100 - (percent or 100)) * 30 / 99), "v") }
			else more = { command.c("libwebp", "v"), command.raw("-lossless"), command.raw(percent and "0" or "1"), command.q(("%d"):format(percent or 100), "v"), command.pix_fmt(percent and "yuva420p" or "bgra", nil) } end
			for _, one in ipairs(more) do list[#list + 1] = one end
			for _, one in ipairs({ command.frames("1", "v"), command.f("image2"), command.raw("-update"), command.raw("1"), command.raw(name) }) do list[#list + 1] = one end
			bench.run(command.call(list), nil, function() bench.find(name, function(file) bench.steps.now(file.read(bench.tell)) end) end)
		end, told)
	end, decode = function(content, format, like, told)
		return workshops.work(workshop, { { ending = format.ending, content = content } }, function(bench)
			bench.run(command.call({ command.hide_banner(), command.loglevel("error"), command.i(bench.names[1] or ""), command.frames("1", "v"), command.vf("scale=flags=accurate_rnd+full_chroma_int"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw("pipe:1") }), nil, function(output)
				local image = images.of_text(memory, like.frame, output)
				bench.tell(image and results.done(image) or results.failed("FFmpeg saved another size"))
			end)
		end, told)
	end } --: is(program, Program)
	return saver(workshop.tools, memory, finder, program)
end
--: is_function(M.with_ffmpeg, { workshops.Workshop, memories.Memory, finding.PictureFinder }, { saving.PictureSaver })

return M
