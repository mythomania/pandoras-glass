-- How wide and high a picture gets, by what is wanted, as plain data (docs/converting.md, "Width and height"). image.resized makes it so.
--
--   resizing.plan(wanted, width, height) -> a ResizePlan; or nil and why, for people: it can't be done for a picture like this
--   resizing.is_changed(plan, width, height) -> whether that is another picture than the one with this width and height
--   resizing.can_misfit(wanted) -> whether there can be pictures that don't fit in their proportions
--   resizing.read(value) -> a WantedDimensions, or nil if it isn't one or wants nothing. resizing.written(wanted) -> it as JSON, for `read`
--   resizing.label(wanted) -> such as "width at most 1600 px"
--   resizing.MOST_SIDE: the most pixels that a side can have
--
--   WantedDimensions: all are optional, and all that are there hold at the same time. A picture changes as little as they allow, and keeps its proportions if it can.
--     width_limits, height_limits, longer_side_limits, shorter_side_limits: SideLimits. The longer and the shorter side: which one that is in the original; of a square, both sides are both
--     scale_percent: of the width and height it has; the limits are applied after that
--     when_misfit: what gives if they can't all hold in its proportions. "cut": it covers the area, and what is beyond that is cut off, as much on both sides. "border": it's whole, with white around it. "stretch": its proportions change.
--       nil: it isn't decided, so there is no ResizePlan for such a picture
--   SideLimits: whole pixels. Both the same: exactly so many
--   ResizePlan: scaled_width, scaled_height: how large the picture is made. result_width, result_height: of the result, which is smaller where it's cut and larger where it has a border. used_misfit: which one was needed, or nil
local json = require("web.json")

local M = {}

--: SideLimits = { at_least = Optional(Number), at_most = Optional(Number) }
--: WantedDimensions = { width_limits = Optional(SideLimits), height_limits = Optional(SideLimits), longer_side_limits = Optional(SideLimits), shorter_side_limits = Optional(SideLimits), scale_percent = Optional(Number), when_misfit = Optional(String) }
--: ResizePlan = { scaled_width = Number, scaled_height = Number, result_width = Number, result_height = Number, used_misfit = Optional(String) }

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
-- What a picture can have at most: the pixels of image.image's, and the side of the formats, of which JPEG's is the smallest but WebP's (16383, which its encoder says).
local MOST_PIXELS, MOST_SIDE = 2 ^ 28, 65535
M.MOST_SIDE = MOST_SIDE
local MISFITS = { cut = true, border = true, stretch = true } --: is(MISFITS, Set(String))
local SIDES = { "width", "height", "longer_side", "shorter_side" } --: is(SIDES, List(String))

local function clamped(value, least, most)
	--: is(value, Number); is(least, Number); is(most, Number)
	--: returns(Number)
	return max(least, min(most, value))
end
local function rounded(value) return max(1, floor(value + 0.5)) end

function M.find_side_limits(wanted, side)
	--: is(wanted, WantedDimensions); is(side, String)
	--: returns(Optional(SideLimits))
	if side == "width" then return wanted.width_limits elseif side == "height" then return wanted.height_limits elseif side == "longer_side" then return wanted.longer_side_limits end
	return wanted.shorter_side_limits
end

function M.plan(wanted, width, height)
	--: is(wanted, WantedDimensions); is(width, Number); is(height, Number)
	--: returns(Optional(ResizePlan), Optional(String))
	-- The limits of both sides; 0: none.
	local least_w, most_w, least_h, most_h = 0, huge, 0, huge
	local function limit(limits, is_width, is_height)
		--: is(limits, Optional(SideLimits)); is(is_width, Boolean); is(is_height, Boolean)
		--: returns()
		if not limits then return end
		local least, most = limits.at_least or 0, limits.at_most or huge
		if is_width then least_w, most_w = max(least_w, least), min(most_w, most) end
		if is_height then least_h, most_h = max(least_h, least), min(most_h, most) end
	end
	limit(wanted.width_limits, true, false)
	limit(wanted.height_limits, false, true)
	limit(wanted.longer_side_limits, width >= height, height >= width)
	limit(wanted.shorter_side_limits, width <= height, height <= width)
	if least_w > most_w or least_h > most_h then return nil, "The limits for its width and height contradict each other." end

	local base = (wanted.scale_percent or 100) / 100
	local least, most = max(least_w / width, least_h / height), min(most_w / width, most_h / height)
	local out = nil --: is(out, Optional(ResizePlan))
	-- Half a pixel is lost by rounding anyway: 800 x 600 fits a picture of 4000 x 3001.
	local loose_least, loose_most = max((least_w - 0.5) / width, (least_h - 0.5) / height), min((most_w + 0.5) / width, (most_h + 0.5) / height)
	if loose_least <= loose_most then
		local by = least <= most and clamped(base, least, most) or clamped((least + most) / 2, loose_least, loose_most)
		local w, h = clamped(rounded(width * by), least_w, most_w), clamped(rounded(height * by), least_h, most_h)
		out = { scaled_width = w, scaled_height = h, result_width = w, result_height = h, used_misfit = nil }
	else
		local misfit = wanted.when_misfit
		if misfit == "cut" then
			local w, h = max(least_w, rounded(width * least)), max(least_h, rounded(height * least))
			out = { scaled_width = w, scaled_height = h, result_width = min(w, most_w), result_height = min(h, most_h), used_misfit = misfit }
		elseif misfit == "border" then
			local w, h = min(most_w, rounded(width * most)), min(most_h, rounded(height * most))
			out = { scaled_width = w, scaled_height = h, result_width = max(w, least_w), result_height = max(h, least_h), used_misfit = misfit }
		elseif misfit == "stretch" then
			local by = clamped(base, most, least)
			local w, h = clamped(rounded(width * by), least_w, most_w), clamped(rounded(height * by), least_h, most_h)
			out = { scaled_width = w, scaled_height = h, result_width = w, result_height = h, used_misfit = misfit }
		end
	end
	if not out then return nil, "It doesn't fit the width and height in its proportions." end
	local w, h = max(out.scaled_width, out.result_width), max(out.scaled_height, out.result_height)
	if w > MOST_SIDE or h > MOST_SIDE or w * h > MOST_PIXELS then return nil, "It would be too large: " .. w .. " × " .. h .. " pixels." end
	return out, nil
end

function M.is_changed(plan, width, height)
	--: is(plan, ResizePlan); is(width, Number); is(height, Number)
	--: returns(Boolean)
	return plan.result_width ~= width or plan.result_height ~= height or plan.scaled_width ~= width or plan.scaled_height ~= height
end

function M.can_misfit(wanted)
	--: is(wanted, WantedDimensions)
	--: returns(Boolean)
	-- Limits of one kind, such as at most for several sides, always fit together.
	local has_least, has_most, count = false, false, 0
	for _, side in ipairs(SIDES) do
		local limits = M.find_side_limits(wanted, side)
		if limits then count, has_least, has_most = count + 1, has_least or limits.at_least ~= nil, has_most or limits.at_most ~= nil end
	end
	return count > 1 and has_least and has_most
end

local function whole(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value >= 1 and value <= MOST_SIDE and floor(value) or nil
end

function M.read(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(WantedDimensions))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	local f, has_any = value.fields, false
	local function limits(name)
		--: is(name, String)
		--: returns(Optional(SideLimits))
		local one = f[name]
		if type(one) ~= "table" or one.discriminator ~= "object" then return nil end
		local out = { at_least = whole(one.fields.at_least), at_most = whole(one.fields.at_most) } --: is(out, SideLimits)
		if not out.at_least and not out.at_most then return nil end
		has_any = true
		return out
	end
	local percent, misfit = f.percent, f.misfit
	local out = { width_limits = limits("width"), height_limits = limits("height"), longer_side_limits = limits("longer_side"), shorter_side_limits = limits("shorter_side"), scale_percent = nil, when_misfit = nil } --: is(out, WantedDimensions)
	if type(misfit) == "string" and MISFITS[misfit] then out.when_misfit = misfit end
	if type(percent) == "number" and percent > 0 and percent ~= 100 then out.scale_percent, has_any = percent, true end
	return has_any and out or nil
end

function M.json_from_dimensions(wanted)
	--: is(wanted, WantedDimensions)
	--: returns(json.Json)
	local fields = {} --: is(fields, Map(String, json.Json))
	if wanted.scale_percent then fields.percent = wanted.scale_percent end
	if wanted.when_misfit then fields.misfit = wanted.when_misfit end
	for _, side in ipairs(SIDES) do
		local limits = M.find_side_limits(wanted, side)
		if limits then
			local own = {} --: is(own, Map(String, json.Json))
			if limits.at_least then own.at_least = limits.at_least end
			if limits.at_most then own.at_most = limits.at_most end
			fields[side] = { discriminator = "object", fields = own }
		end
	end
	return { discriminator = "object", fields = fields }
end

local NAMES = { width = "width", height = "height", longer_side = "longer side", shorter_side = "shorter side" } --: is(NAMES, Map(String, String))
local GIVES = { cut = "cut to fit", border = "white border", stretch = "stretched" } --: is(GIVES, Map(String, String))
function M.label(wanted)
	--: is(wanted, WantedDimensions)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	local percent, misfit = wanted.scale_percent, wanted.when_misfit
	if percent then parts[1] = percent .. "%" end
	for _, side in ipairs(SIDES) do
		local limits = M.find_side_limits(wanted, side)
		if limits then
			local least, most = limits.at_least, limits.at_most
			local text = least == most and ("%d"):format(least or 0) or least and most and ("%d to %d"):format(least, most) or least and ("at least %d"):format(least) or ("at most %d"):format(most or 0)
			parts[#parts + 1] = (NAMES[side] or "") .. " " .. text .. " px"
		end
	end
	if misfit and M.can_misfit(wanted) then parts[#parts + 1] = GIVES[misfit] end
	return table.concat(parts, ", ")
end

return M
