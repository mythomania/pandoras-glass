-- Going from a thing to its neighbors in the place it was opened from, such as a folder as it was sorted and filtered, or the results of a search. Whatever opens a
-- thing can hand one of these along with it; whoever shows the thing only knows this, and not what kind of place it is. A place that hands none has no next item.
--
--   Stepping: all but step are optional, each by itself, as a place offers what it can
--     step(from, by, told): from: what is shown now. by: 1: the next there, -1: the one before. told(the neighbor), or told(nil) if there is none
--     position(from) -> its number there, from 1; nil: unknown, such as before the place was read
--     count() -> how many there are, and whether that is only the least it can be, as while more are found; nil: unknown
--     go(position, told): told(what is there), or told(nil)
--     glance(position) -> the name of what is there, from what the place has anyway; nil: unknown
--     follow(changed) -> what ends it: changed() whenever position or count can be other ones
--     out() -> what stepping.Make makes it from again after a new start, as JSON; nil: this place can't be reached again
--   stepping.fixed(list, is_there, is_cut) -> a Stepping through these, in this order. is_there(at): whether it still exists; one that doesn't is passed over.
--     is_cut: the place had more than these, and nobody knows how many, as a search that was ended early
--   stepping.says(steps, from, position) -> where `from` is, for people: "14 of 230". position: instead of the one of `from`, such as while a slider is dragged. "": nothing is known
--   stepping.toolbar(steps, label, key, from, go, changed) -> a ui.toolbar's Toolbar with buttons for the actions "previous_item" and "next_item", where it is, and a slider through the place if it can go to
--     a position and has a count that doesn't grow. label(id): what an action is called. key(id): the key it is bound to, as people read it; nil: none. from(): what is shown now. go(to): shows that instead. changed(): the slider is held somewhere else, so the row is to be drawn again
local json = require("web.json")
local toolbars = require("ui.toolbar")

local M = {}

--: local Json = json.Json
--: Known = { at = String, name = String }
--: Stepping = {
--:   step = Function({ Known, Number, Function({ Optional(Known) }, {}) }, {}),
--:   position = Optional(Function({ Known }, { Optional(Number) })),
--:   count = Optional(Function({}, { Optional(Number), Boolean })),
--:   go = Optional(Function({ Number, Function({ Optional(Known) }, {}) }, {})),
--:   glance = Optional(Function({ Number }, { Optional(String) })),
--:   follow = Optional(Function({ Function({}, {}) }, { Function({}, {}) })),
--:   out = Optional(Function({}, { Optional(Json) })),
--: }
--: Make = Function({ Json }, { Optional(Stepping) })

local floor, max, min = math.floor, math.max, math.min

function M.fixed(list, is_there, is_cut)
	--: is(list, List(Known)); is(is_there, Function({ String }, { Boolean })); is(is_cut, Boolean)
	local function index_of(from)
		--: is(from, Known)
		for i, one in ipairs(list) do if one.at == from.at then return i end end
		return nil
	end
	--: is_function(index_of, { Known }, { Optional(Number) })
	local own = { step = function(from, by, told)
		local i = index_of(from)
		while i do
			i = i + by
			local one = list[i]
			if not one then break end
			if is_there(one.at) then return told(one) end
		end
		told(nil)
	end, position = index_of, count = function() return #list, is_cut end, go = function(position, told)
		local one = list[position]
		told(one and is_there(one.at) and one or nil)
	end, glance = function(position)
		local one = list[position]
		return one and one.name
	end } --: is(own, Stepping)
	return own
end
--: is_function(M.fixed, { List(Known), Function({ String }, { Boolean }), Boolean }, { Stepping })

local function written(n)
	--: is(n, Number)
	local groups = ""
	while n >= 1000 do n, groups = floor(n / 1000), (",%03d"):format(n % 1000) .. groups end
	return ("%d"):format(n) .. groups
end
--: is_function(written, { Number }, { String })

function M.says(steps, from, position)
	--: is(steps, Stepping); is(from, Known); is(position, Optional(Number))
	local at = position or steps.position and steps.position(from) or nil
	local count, grows = nil, false --: is(count, Optional(Number))
	if steps.count then count, grows = steps.count() end
	if at and count then return written(at) .. (grows and " of at least " or " of ") .. written(count) end
	if at then return "Item " .. written(at) end
	if not count then return "" end
	if grows then return "At least " .. written(count) .. (count == 1 and " item" or " items") end
	return count == 1 and "1 item" or written(count) .. " items"
end
--: is_function(M.says, { Stepping, Known, Optional(Number) }, { String })

function M.toolbar(steps, label, key, from, go, changed)
	--: is(steps, Stepping); is(label, Function({ String }, { String })); is(key, Function({ String }, { Optional(String) })); is(from, Function({}, { Known })); is(go, Function({ Known }, {})); is(changed, Function({}, {}))
	-- Where the slider is held, while it is.
	local dragged = nil --: is(dragged, Optional(Number))
	-- A toolbar's button shows only its sign, and its label is all that the pointer over it is told: the key has to be in the label, as on the player's buttons.
	local function button(id, sign)
		--: is(id, String); is(sign, String)
		local text, bound = label(id), key(id)
		local new = { is = "button", id = id, sign = sign, label = bound and text .. " (" .. bound .. ")" or text } --: is(new, toolbars.Button)
		return new
	end
	--: is_function(button, { String, String }, { toolbars.Button })
	local out = { id = "items", label = "Items", is_idle_hidden = function() return false end, parts = function()
		local parts = { button("previous_item", "step_back"), button("next_item", "step_forward") } --: is(parts, List(toolbars.Part))
		local now = from()
		local says = M.says(steps, now, dragged)
		local count, grows = nil, false --: is(count, Optional(Number))
		if steps.count then count, grows = steps.count() end
		local go_to, position = steps.go, steps.position
		local here = position and position(now)
		if go_to and position and here and count and count > 1 and not grows then
			local total = count
			local last = total - 1
			local function at_of(value)
				--: is(value, Number)
				return max(1, min(total, floor(value * last + 0.5) + 1))
			end
			--: is_function(at_of, { Number }, { Number })
			local glance = steps.glance
			parts[#parts + 1] = { is = "slider", id = "item_position", label = "Position", value = function() return ((dragged or position(from()) or 1) - 1) / last end, text = function() return M.says(steps, from(), dragged) end, set = function(value, is_dragged)
				local to = at_of(value)
				local before = dragged
				dragged = is_dragged and to or nil
				if before ~= dragged then changed() end
				if is_dragged then return end
				-- One step for a whole drag: what was passed on the way was never shown.
				if to ~= position(from()) then go_to(to, function(one) if one then go(one) end end) end
			end, tip = glance and function(value) return { text = glance(at_of(value)) or "" } end or nil }
		end
		if says ~= "" then parts[#parts + 1] = { is = "text", id = "item_count", text = says, widest = count and M.says(steps, now, count) or says } end
		return parts
	end } --: is(out, toolbars.Toolbar)
	return out
end
--: is_function(M.toolbar, { Stepping, Function({ String }, { String }), Function({ String }, { Optional(String) }), Function({}, { Known }), Function({ Known }, {}), Function({}, {}) }, { toolbars.Toolbar })

return M
