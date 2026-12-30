-- What the width and height that are wanted mean for each of many pictures, before they're converted (docs/converting.md, "Width and height").
--
--   dimension_sorting.sorted(found, how) -> ImagesByDimensions. found: those that can be converted. how: what's wanted, with its dimensions
--   ImagesByDimensions:
--     changed_images: those that are converted, with the pixels that they or their copies have at most
--     left_images: those that aren't, with the reason, in the order in which they were found
--     misfit_count: so many can't have it in their proportions, whatever gives. enlarged_count: so many get larger. unmeasured_count: so many aren't known to fit, as only decoding them says how large they are
local converting = require("picture.converting")
local picture_formats = require("pdog.picture_formats")
local resizing = require("picture.resizing")

local M = {}

--: LeftImage = { left_path = String, left_why = String }
--: ImagesByDimensions = { changed_images = List(converting.ImageToConvert), left_images = List(LeftImage), misfit_count = Number, enlarged_count = Number, unmeasured_count = Number }

function M.sorted(found, how)
	--: is(found, List(converting.ImageToConvert)); is(how, picture_formats.How)
	--: returns(ImagesByDimensions)
	local out = { changed_images = {}, left_images = {}, misfit_count = 0, enlarged_count = 0, unmeasured_count = 0 } --: is(out, ImagesByDimensions)
	local wanted = how.wanted_dimensions
	local already = "Already " .. picture_formats.label({ format = how.format }) .. (how.most_bytes and " and small enough" or "") .. (wanted and ", with this width and height." or ".")
	-- While it isn't decided what gives, any of them shows which pictures it's needed for.
	local tried = wanted --: is(tried, Optional(resizing.WantedDimensions))
	if wanted and not wanted.when_misfit then
		tried = { width_limits = wanted.width_limits, height_limits = wanted.height_limits, longer_side_limits = wanted.longer_side_limits, shorter_side_limits = wanted.shorter_side_limits, scale_percent = wanted.scale_percent, when_misfit = "stretch" }
	end
	for _, one in ipairs(found) do
		local width, height = one.image_width, one.image_height
		local plan, why, is_same, pixels = nil, nil, tried == nil, one.image_pixels --: is(plan, Optional(resizing.ResizePlan)); is(why, Optional(String)); is(pixels, Optional(Number))
		if tried and width and height then
			plan, why = resizing.plan(tried, width, height)
			if plan then
				is_same = not resizing.is_changed(plan, width, height)
				pixels = math.max(width * height, plan.scaled_width * plan.scaled_height, plan.result_width * plan.result_height)
				if plan.used_misfit then out.misfit_count = out.misfit_count + 1 end
				if plan.scaled_width > width or plan.scaled_height > height then out.enlarged_count = out.enlarged_count + 1 end
			end
		elseif tried then
			out.unmeasured_count = out.unmeasured_count + 1
		end
		if why then
			out.left_images[#out.left_images + 1] = { left_path = one.original_path, left_why = why }
		elseif is_same and one.is_already_so then
			out.left_images[#out.left_images + 1] = { left_path = one.original_path, left_why = already }
		else
			out.changed_images[#out.changed_images + 1] = { original_path = one.original_path, copy_folder = one.copy_folder, copy_name = one.copy_name, is_copy_numbered = one.is_copy_numbered, image_pixels = pixels, image_width = width, image_height = height, is_already_so = one.is_already_so }
		end
	end
	return out
end

return M
