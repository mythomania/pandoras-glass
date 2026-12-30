-- The windows of converting many pictures (pdog.converting): what will be done, before it's done, and which pictures weren't converted, at the end.
--
--   converting_window.open(options, as of pdog.confirm, title, page, closed) -> close, or nil and why there's no window. page(look, kept) -> what is in it, asked for again when something it reads changes. closed(): it's gone, however
--   converting_window.reasons(reasons, look, unfolded, press) -> Things: for each reason a line that unfolds into the names. unfolded: which are open. press(path): a name was pressed; nil: they can't be
--   ImagesByReason: reason_order: the reasons, in the order in which they came. images_of_reason: of each, the paths of those that have it. all_images: how many. add_to_reason(path, why)
local confirm = require("pdog.confirm")
local bindings = require("ui.bindings")
local edged = require("ui.edged")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local seens = require("pdog.seen")
local shown = require("ui.shown")
local things = require("ui.things")
local ui_windows = require("ui.window")

local M = {}

--: ImagesByReason = { reason_order = List(String), images_of_reason = Map(String, List(String)), all_images = Number, add_to_reason = Function({ String, String }, {}) }
--: UnfoldedReasons = { is_unfolded = Function({ String }, { Boolean }), set_unfolded = Function({ String, Boolean }, {}) }

local WIDE, HIGH = 520, 600
-- So many names are listed for a reason. The others are counted.
local MOST_NAMES = 200

function M.new_reasons()
	--: returns(ImagesByReason)
	local reasons = { reason_order = {}, images_of_reason = {}, all_images = 0, add_to_reason = function() end } --: is(reasons, ImagesByReason)
	reasons.add_to_reason = function(path, why)
		if not reasons.images_of_reason[why] then reasons.images_of_reason[why], reasons.reason_order[#reasons.reason_order + 1] = {}, why end
		local paths = reasons.images_of_reason[why]
		if paths then paths[#paths + 1] = path end
		reasons.all_images = reasons.all_images + 1
	end
	return reasons
end

function M.reasons(reasons, look, unfolded, press)
	--: is(reasons, ImagesByReason); is(look, looks.Sheet); is(unfolded, UnfoldedReasons); is(press, Optional(Function({ String }, {})))
	--: returns(List(things.Thing))
	local out = {} --: is(out, List(things.Thing))
	for _, why in ipairs(reasons.reason_order) do
		local paths = reasons.images_of_reason[why] or {}
		local inside = {} --: is(inside, List(things.Thing))
		if unfolded.is_unfolded(why) then
			for i, path in ipairs(paths) do
				if i > MOST_NAMES then
					inside[i] = { kind = "text", key = "more", look = look.about, text = "and " .. #paths - MOST_NAMES .. " more" }
					break
				end
				local name = path:match("([^/]+)/*$") or path
				if press then inside[i] = { kind = "button", key = path, look = look.button, text = name, press = function() press(path) end } else inside[i] = { kind = "text", key = path, look = look.about, text = name } end
			end
		end
		out[#out + 1] = { kind = "unfold", key = "why " .. why, text = #paths .. ": " .. why, open = unfolded.is_unfolded(why), set = function(is_open) unfolded.set_unfolded(why, is_open) end, inside = { kind = "group", key = "names", look = look.device, children = inside } }
	end
	return out
end

function M.open(o, title, page, closed)
	--: is(o, confirm.Options); is(title, String); is(page, Function({ looks.Sheet, keeping.Kept }, { List(things.Thing) })); is(closed, Function({}, {}))
	--: returns(Optional(Function({}, {})), Optional(String))
	local kept, opened, is_over = keeping.new(nil), nil, false --: is(opened, Optional(ui_windows.Opened))
	local function finish()
		--: returns()
		if is_over then return end
		is_over = true
		if opened then opened.close() end
		closed()
	end
	local window, why = o.windows:open({ title = title, person = o.person, kept = kept, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 320, min_h = 200,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = function()
			local look = o.seen().sharing
			return { title = title, look = look, top = {}, main = { kind = "group", key = "all", look = look.everything, children = page(look, kept) } }
		end }),
		with = function()
			return { event = function(e)
				if e.type ~= "key" then return false end
				local pressed = bindings.of_key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time })
				return pressed ~= nil and bindings.run(o.bindings, { ["palette close"] = bindings.does(finish) }, "palette", pressed, true, { x = nil, y = nil, is_held = false, on = nil })
			end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
		end, closed = finish })
	if not window then
		is_over = true
		return nil, why or "there is no window"
	end
	opened = window
	return finish, nil
end

return M
