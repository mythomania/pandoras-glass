-- Where a person says how wide and high pictures get: one row for each limit, with a list of what kind it is and the numbers for it.
--
--   dimension_fields.new(now_ms, first, changed) -> DimensionFields. first: what's wanted at first, or nil. changed(): something else is wanted now
--   DimensionFields:
--     chosen_dimensions() -> what is wanted (picture.resizing's WantedDimensions), or nil: nothing. Then why it can't be used as it's typed, or nil
--     dimension_rows(look, kept) -> Things. kept: ui.kept's, of the window that they're in
--     misfit_rows(look) -> the ways in which a picture can give, of which one is chosen; none is at first
local controls = require("ui.control")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local resizing = require("picture.resizing")
local things = require("ui.things")

local M = {}

--: DimensionFields = { chosen_dimensions = Function({}, { Optional(resizing.WantedDimensions), Optional(String) }), dimension_rows = Function({ looks.Sheet, keeping.Kept }, { List(things.Thing) }), misfit_rows = Function({ looks.Sheet }, { List(things.Thing) }) }
--: DimensionRow = { row_id = String, any_label = String }

local ROWS = { { row_id = "width", any_label = "Any width" }, { row_id = "height", any_label = "Any height" }, { row_id = "longer side", any_label = "Any longer side" }, { row_id = "shorter side", any_label = "Any shorter side" } } --: is(ROWS, List(DimensionRow))
local KINDS = { "any", "exactly", "at most", "at least", "between" } --: is(KINDS, List(String))
local MISFITS = { { "cut", "Cut off what doesn't fit" }, { "border", "Add a white border" }, { "stretch", "Stretch" } } --: is(MISFITS, List(List(String)))

function M.new(now_ms, first, changed)
	--: is(now_ms, Function({}, { Number })); is(first, Optional(resizing.WantedDimensions)); is(changed, Function({}, {}))
	--: returns(DimensionFields)
	-- By the row: its kind, and the texts of its fields by their keys.
	local kinds, texts, misfit = {}, {}, nil --: is(kinds, Map(String, String)); is(texts, Map(String, String)); is(misfit, Optional(String))
	local function begin(row, limits)
		--: is(row, String); is(limits, Optional(resizing.SideLimits))
		--: returns()
		if not limits then return end
		local least, most = limits.at_least, limits.at_most
		kinds[row] = least and most and (least == most and "exactly" or "between") or least and "at least" or "at most"
		texts[row .. " first"] = ("%d"):format(least or most or 0)
		if least and most and least ~= most then texts[row .. " second"] = ("%d"):format(most) end
	end
	if first then
		begin("width", first.width_limits)
		begin("height", first.height_limits)
		begin("longer side", first.longer_side_limits)
		begin("shorter side", first.shorter_side_limits)
		misfit = first.when_misfit
		local percent = first.scale_percent
		if percent then texts.percent = ("%.6g"):format(percent) end
	end
	local function number_of(key)
		--: is(key, String)
		--: returns(Optional(Number))
		local text = (texts[key] or ""):match("^%s*(%d+%.?%d*)%s*$")
		return text and tonumber(text)
	end
	local function limits_of(row, problems)
		--: is(row, String); is(problems, List(String))
		--: returns(Optional(resizing.SideLimits))
		local kind = kinds[row] or "any"
		if kind == "any" then return nil end
		local one_side, other_side = number_of(row .. " first"), number_of(row .. " second")
		local is_between = kind == "between"
		for _, one in ipairs({ one_side or 0, is_between and (other_side or 0) or 1 }) do
			if one < 1 or one % 1 ~= 0 or one > resizing.MOST_SIDE then
				problems[#problems + 1] = ("Enter the %s in whole pixels, up to %d."):format(row, resizing.MOST_SIDE)
				return nil
			end
		end
		local out = { at_least = kind ~= "at most" and one_side or nil, at_most = (kind == "at most" or kind == "exactly") and one_side or is_between and other_side or nil } --: is(out, resizing.SideLimits)
		if is_between and (one_side or 0) > (other_side or 0) then out.at_least, out.at_most = other_side, one_side end
		return out
	end
	local function chosen_dimensions()
		--: returns(Optional(resizing.WantedDimensions), Optional(String))
		local problems = {} --: is(problems, List(String))
		local out = { width_limits = limits_of("width", problems), height_limits = limits_of("height", problems), longer_side_limits = limits_of("longer side", problems), shorter_side_limits = limits_of("shorter side", problems), scale_percent = nil, when_misfit = misfit } --: is(out, resizing.WantedDimensions)
		if (texts.percent or ""):find("%S") then
			local percent = number_of("percent")
			if percent and percent > 0 then out.scale_percent = percent ~= 100 and percent or nil else problems[#problems + 1] = "Enter the percentage as a number above 0." end
		end
		if problems[1] then return nil, problems[1] end
		if not (out.width_limits or out.height_limits or out.longer_side_limits or out.shorter_side_limits or out.scale_percent) then return nil, nil end
		return out, nil
	end
	local function dimension_rows(look, kept)
		--: is(look, looks.Sheet); is(kept, keeping.Kept)
		--: returns(List(things.Thing))
		local out = {} --: is(out, List(things.Thing))
		local function field(key, label)
			--: is(key, String); is(label, String)
			--: returns(things.Thing)
			return { kind = "field", key = key, look = look.number, label = label, field = kept:field(key, { text = texts[key], now_ms = now_ms, changed = function(read)
				texts[key] = read()
				changed()
			end }) }
		end
		for _, row in ipairs(ROWS) do
			local id = row.row_id
			local kind, name = kinds[id] or "any", id:sub(1, 1):upper() .. id:sub(2)
			local source = { count = function() return #KINDS end, key_at = function(i) return KINDS[i] end, index_of = function(key)
				for i, one in ipairs(KINDS) do if one == key then return i, true end end
				return nil, false
			end, name = function(key) return key == "any" and row.any_label or name .. " " .. key end } --: is(source, controls.Source)
			local children = { { kind = "one_of", key = "kind", label = name, look = look.choice, source = source, value = kind, set = function(to)
				kinds[id] = to
				changed()
			end } } --: is(children, List(things.Thing))
			if kind ~= "any" then
				children[2] = field(id .. " first", kind == "between" and name .. ", smallest (pixels)" or name .. " (pixels)")
				if kind == "between" then
					children[3] = { kind = "text", key = "and", text = "and" }
					children[4] = field(id .. " second", name .. ", largest (pixels)")
				end
				children[#children + 1] = { kind = "text", key = "unit", text = "px" }
			end
			out[#out + 1] = { kind = "group", key = id, look = look.actions, children = children }
		end
		out[#out + 1] = { kind = "group", key = "percent", look = look.actions, children = { { kind = "text", key = "scale", text = "Scale to" }, field("percent", "Scale (percent)"), { kind = "text", key = "unit", text = "%" } } }
		return out
	end
	local function misfit_rows(look)
		--: is(look, looks.Sheet)
		--: returns(List(things.Thing))
		local children = {} --: is(children, List(things.Thing))
		for i, one in ipairs(MISFITS) do
			local id, label = one[1] or "", one[2] or ""
			children[i] = { kind = "check", key = id, text = label, checked = misfit == id and "true" or "false", set = function(is_on)
				misfit = is_on and id or nil
				changed()
			end }
		end
		return { { kind = "group", key = "misfit", look = look.device, children = children } }
	end
	return { chosen_dimensions = chosen_dimensions, dimension_rows = dimension_rows, misfit_rows = misfit_rows }
end

return M
