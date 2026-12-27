-- A Way for files that are also texts, such as some formats of images: “Show as text” shows and edits the text in the same window, and another action goes back.
--
--   also_text(inner, { text, back }) -> a Way with the id of `inner`. text: the Way for texts. back: the id of the action that goes back, such as "as_picture"
--
-- `inner` stays open meanwhile, so that it's as it was after going back. Both have the content of the file, so only one of them can have unsaved changes.
local changes = require("things.changes")
local invoking = require("actions.invoking")
local json = require("web.json")
local text_files = require("everything.text_files")
local way = require("everything.way")

--: Options = { text = way.Way, back = String }

return function(inner, o)
	--: is(inner, way.Way); is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local function made(first)
			--: is(first, way.View)
			local text, now, noted, is_closed, is_opening = nil, first, changes.new(), false, false --: is(text, Optional(way.View)); is(now, way.View)
			local function both()
				local all, own = { first }, text --: is(all, List(way.View))
				if own then all[2] = own end
				return all
			end
			--: is_function(both, {}, { List(way.View) })
			local function unsaved_of(one)
				--: is(one, Optional(way.View))
				local own = one and one.unsaved
				return own ~= nil and own()
			end
			--: is_function(unsaved_of, { Optional(way.View) }, { Boolean })
			local show = nil --: is(show, Optional(Function({ Boolean }, {})))
			-- How large the window was when each was left, and how large it had asked to be, so that it's as large again after going back.
			local left = {} --: is(left, Map(String, { w = Number, h = Number, wide = Number, high = Number }))
			local room_w, room_h = nil, nil --: is(room_w, Optional(Number)); is(room_h, Optional(Number))
			local function key() return now == first and "first" or "text" end
			--: is_function(key, {}, { String })
			-- What draws the window takes `large`, `pictures` and `documents` once. Everything else is read from the view when it's needed.
			local view = { large = function(name)
				noted:read("")
				local own = now.large
				return own and own(name) or nil
			end, pictures = function(name)
				noted:read("")
				local own = now.pictures
				return own and own(name) or nil
			end, begins_editing = first.begins_editing, page = function()
				noted:read("")
				return now.page()
			end, size = function(w, h)
				room_w, room_h = w, h
				local wide, high = now.size(w, h)
				local before = left[key()]
				if before and before.wide == wide and before.high == high then return before.w, before.h end
				return wide, high
			end, close = function(done)
				is_closed = true
				local own = text
				first.close(function() if own then own.close(done) else done() end end)
			end, closing = function()
				for _, one in ipairs(both()) do
					local own = one.closing
					if own then own() end
				end
			end, unsaved = function()
				noted:read("")
				return unsaved_of(first) or unsaved_of(text)
			end, out = function()
				local fields = {} --: is(fields, Map(String, json.Json))
				for _, one in ipairs(both()) do
					local out = one.out()
					if type(out) == "table" and out.is == "object" then for name, value in pairs(out.fields) do fields[name] = value end else end
				end
				if now ~= first then fields.as = "text" end
				return { is = "object", fields = fields }
			end, actions = function()
				noted:read("")
				local out = now.actions()
				out[#out + 1] = { id = now == first and "as_text" or o.back, needs = {}, run = function(_, context)
					local go = show
					if go then go(now == first) end
					context.finish()
				end }
				return out
			end, looked = function()
				first.looked()
				local own = text
				if own then own.looked() end
			end } --: is(view, way.View)
			local function put(new)
				--: is(new, way.View)
				now = new
				view.about, view.zoom, view.says, view.notes, view.choosers, view.shape, view.given, view.behind = new.about, new.zoom, new.says, new.notes, new.choosers, new.shape, new.given, new.behind
				view.mode, view.is_shaped, view.takes, view.tools, view.again, view.reload, view.is_paper, view.text = new.mode, new.is_shaped, new.takes, new.tools, new.again, new.reload, new.is_paper, new.text
				view.history, view.is_shared, view.cancel, view.label, view.toolbars, view.hold = new.history, new.is_shared, new.cancel, new.label, new.toolbars, new.hold
			end
			local function switch(new)
				--: is(new, way.View)
				local of_window = around.window_size
				if of_window then
					local w, h = of_window()
					local wide, high = now.size(room_w, room_h)
					if w > 0 and h > 0 and wide and high then left[key()] = { w = w, h = h, wide = wide, high = high } end
				end
				around.edited(false)
				put(new)
				local field = new.text and new.text()
				if field then field:ask() end
				noted:wrote("")
				around.keep()
			end
			local function show_other(is_text)
				--: is(is_text, Boolean)
				if unsaved_of(now) then return around.say("Save or discard the changes first to show the file " .. (is_text and "as text." or "as an image.")) end
				local own = text
				if not is_text or own then
					-- What was saved since.
					local new = is_text and own or first
					new.looked()
					return switch(new)
				end
				if is_opening then return end
				is_opening = true
				o.text.open(around, function(new)
					is_opening = false
					if not new then return around.say("This file can't be shown as text.") end
					if is_closed then return new.close(way.nothing) end
					text = new
					switch(new)
				end)
			end
			--: is_function(show_other, { Boolean }, {})
			show = show_other
			local saved = around.saved
			put(first)
			if type(saved) ~= "table" or saved.is ~= "object" or saved.fields.as ~= "text" then return told(view) end
			o.text.open(around, function(new)
				if new then
					text = new
					put(new)
				end
				told(view)
			end)
		end
		--: is_function(made, { way.View }, {})
		inner.open(around, function(view)
			if not view then return told(nil) end
			around.begins(function(begins)
				if begins.is == "done" and text_files.recognized(begins.value, "", way.BEGINS) then made(view) else told(view) end
			end)
		end)
	end
	local own = { id = inner.id, shows = inner.shows, open = open, small = inner.small, asked = inner.asked } --: is(own, way.Way)
	return own
end
