-- A Way for things that can be shown in more than one way: `inner` shows them first, an action for each other view shows that one in the same window, and another
-- action goes back. everything.ways.also_text is this with the text as the only other view.
--
--   also.text(text, kind, first) -> the Other that shows a file as text with the Way `text`, for what is recognized as a text. kind, first: as the Other has them, or nil
--   also.new(inner, { others, back }) -> a Way with the id of `inner`. back: the id of the action that goes back to `inner`'s view, such as "as_picture"
--     others: each an Other:
--       as: what the window keeps to say that this view is shown. action: the id of the action that shows it
--       open(around, told): as a Way's
--       offers(around, begins, hear): hear(whether this thing can be shown so). begins: its first way.BEGINS bytes
--       shares: it changes the same content as `inner`, so only one of the two can have unsaved changes, and they're saved or discarded before the other is shown
--       blocked: what is said then. cant: what is said if it can't be opened
--       first(around): whether it's shown when the thing opens, unless the person went back; nil: never
--       kind(around): the Kind that this thing is, if files of it can open in this view by a setting; nil: there is no such setting
--
-- A view stays open once it was shown, so that it's as it was when the person comes back to it.
local changes = require("things.changes")
local invoking = require("actions.invoking")
local json = require("web.json")
local text_files = require("everything.text_files")
local texts = require("unicode.texts")
local way = require("everything.way")

-- The entry of the setting `default_view` that says whether files of a kind open in an Other's view. id: the entry's. value: what it has if they do. back: what it has if they
-- open as `inner` shows them. label: the kind, as in "Always open SVG files as…"
--: Kind = {
--:   id = String,
--:   value = String,
--:   back = String,
--:   label = String,
--: }
--: Other = {
--:   as = String,
--:   action = String,
--:   open = Function({ way.Around, Function({ Optional(way.View) }, {}) }, {}),
--:   offers = Function({ way.Around, String, Function({ Boolean }, {}) }, {}),
--:   shares = Boolean,
--:   blocked = String,
--:   cant = String,
--:   first = Optional(Function({ way.Around }, { Boolean })),
--:   kind = Optional(Function({ way.Around }, { Optional(Kind) })),
--: }
--: Options = {
--:   others = List(Other),
--:   back = String,
--: }

local M = {}

function M.text(text, kind, first)
	--: is(text, way.Way); is(kind, Optional(Function({ way.Around }, { Optional(Kind) }))); is(first, Optional(Function({ way.Around }, { Boolean })))
	local own = { as = "text", action = "as_text", open = text.open, offers = function(_, begins, hear) hear(text_files.recognized(begins, "", way.BEGINS) ~= nil) end, shares = true,
		blocked = "Save or discard the changes first.", cant = "This file can't be shown as text.", first = first, kind = kind } --: is(own, Other)
	return own
end
--: is_function(M.text, { way.Way, Optional(Function({ way.Around }, { Optional(Kind) })), Optional(Function({ way.Around }, { Boolean })) }, { Other })

-- What the view of an Other that doesn't share saved, for it to open with; also.new keeps it under `as`.
-- Such a view also takes around.kept:under(as): with the window's names it would be given the text field of
-- the views that show the file itself, and with it their unsaved text.
function M.saved_of(around, as)
	--: is(around, way.Around); is(as, String)
	local saved = around.saved
	return type(saved) == "table" and saved.is == "object" and saved.fields[as] or nil
end
--: is_function(M.saved_of, { way.Around, String }, { Optional(json.Json) })

function M.new(inner, o)
	--: is(inner, way.Way); is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local function made(first, offered)
			--: is(first, way.View); is(offered, List(Other))
			-- opened: the other views that were shown, by `as`. shown: the Other whose view is seen; nil: that of `inner`.
			local opened, now, noted, is_closed, is_opening = {}, first, changes.new(), false, false --: is(opened, Map(String, way.View)); is(now, way.View)
			local shown, went_back = nil, false --: is(shown, Optional(Other))
			local function all()
				local out = { first } --: is(out, List(way.View))
				for _, one in ipairs(offered) do out[#out + 1] = opened[one.as] end
				return out
			end
			--: is_function(all, {}, { List(way.View) })
			local function unsaved_of(one)
				--: is(one, Optional(way.View))
				local own = one and one.unsaved
				return own ~= nil and own()
			end
			--: is_function(unsaved_of, { Optional(way.View) }, { Boolean })
			local show = nil --: is(show, Optional(Function({ Optional(Other), Function({}, {}) }, {})))
			-- How large the window was when each was left, and how large it had asked to be, so that it's as large again after going back.
			local left = {} --: is(left, Map(String, { w = Number, h = Number, wide = Number, high = Number }))
			local room_w, room_h = nil, nil --: is(room_w, Optional(Number)); is(room_h, Optional(Number))
			local function key() return shown and shown.as or "first" end
			--: is_function(key, {}, { String })
			-- A view with an own text or table exchanges its tools itself when it goes from one to the other.
			local take_tools = function() end --: is(take_tools, Function({}, {}))
			-- What draws the window takes `large`, `pictures` and `documents` once. Everything else is read from the view when it's needed.
			local view = { large = function(name)
				noted:read("")
				local own = now.large
				return own and own(name) or nil
			end, pictures = function(name)
				noted:read("")
				local own = now.pictures
				return own and own(name) or nil
			end, documents = function(name)
				noted:read("")
				local own = now.documents
				if not own then error("the view has no document " .. name, 0) end
				return own(name)
			end, begins_editing = first.begins_editing, page = function()
				noted:read("")
				local made = now.page()
				take_tools()
				return made
			end, size = function(w, h)
				room_w, room_h = w, h
				local wide, high = now.size(w, h)
				local before = left[key()]
				if before and before.wide == wide and before.high == high then return before.w, before.h end
				return wide, high
			end, close = function(done)
				is_closed = true
				local rest = all()
				local function next_(i)
					--: is(i, Number)
					local one = rest[i]
					if one then one.close(function() next_(i + 1) end) else done() end
				end
				--: is_function(next_, { Number }, {})
				next_(1)
			end, closing = function()
				for _, one in ipairs(all()) do
					local own = one.closing
					if own then own() end
				end
			end, unsaved = function()
				noted:read("")
				for _, one in ipairs(all()) do if unsaved_of(one) then return true end end
				return false
			end, out = function()
				local fields = {} --: is(fields, Map(String, json.Json))
				local function add(one)
					--: is(one, way.View)
					local out = one.out()
					if type(out) == "table" and out.is == "object" then for name, value in pairs(out.fields) do fields[name] = value end else end
				end
				--: is_function(add, { way.View }, {})
				add(first)
				for _, one in ipairs(offered) do
					local own = opened[one.as]
					if own and one.shares then add(own) elseif own then fields[one.as] = own.out() end
				end
				local other = shown
				if other then fields.as = other.as end
				if went_back then fields.went_back = true end
				return { is = "object", fields = fields }
			end, actions = function()
				noted:read("")
				take_tools()
				local out, has = {}, {} --: is(out, List(invoking.Action)); is(has, Set(String))
				-- A view that doesn't share shows something made of the file, as the card's document. Its own "as_…" actions
				-- would show that in another way, so "Show as text" there would be the text that was made. In their place
				-- are those of `inner`'s view, which then also go back to it: "Show as text" is the file's text.
				local is_made = shown ~= nil and not shown.shares
				for _, one in ipairs(now.actions()) do
					if not (is_made and texts.starts(one.id, "as_")) then out[#out + 1], has[one.id] = one, true end
				end
				if is_made then
					for _, one in ipairs(first.actions()) do
						local run = one.run
						if texts.starts(one.id, "as_") and not has[one.id] then
							has[one.id] = true
							out[#out + 1] = { id = one.id, needs = one.needs, run = function(given, context)
								local go = show
								if go then go(nil, way.nothing) end
								return run(given, context)
							end }
						end
					end
				end
				local function add(id, other)
					--: is(id, String); is(other, Optional(Other))
					-- A view's own action of that name comes first, as "Show as text" of a document.
					if has[id] then return end
					has[id] = true
					-- It's over once the view is shown, or once it's said why it isn't: whoever opens the thing in this view waits for that (thing_window's Wanted).
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						local go = show
						if go then go(other, context.finish) else context.finish() end
					end }
				end
				--: is_function(add, { String, Optional(Other) }, {})
				if shown then add(o.back, nil) end
				for _, one in ipairs(offered) do if one ~= shown then add(one.action, one) end end
				return out
			end, looked = function() for _, one in ipairs(all()) do one.looked() end end, shows_as = function()
				local other, inner_shows = shown, first.shows_as
				return other and other.action or inner_shows and inner_shows() or o.back
			end, default_of = function(id)
				local setting_of = around.view_setting
				if not setting_of then return nil end
				-- usual: the Other that the settings open the thing with. kinds: the settings that say so, of the Others it has.
				local usual, kinds = nil, {} --: is(usual, Optional(Other)); is(kinds, List({ other = Other, kind = Kind, setting = way.ViewSetting }))
				for _, one in ipairs(offered) do
					local first_of, kind_of = one.first, one.kind
					if not usual and first_of and first_of(around) then usual = one end
					local kind = kind_of and kind_of(around)
					local setting = kind and setting_of(kind.id)
					if kind and setting then kinds[#kinds + 1] = { other = one, kind = kind, setting = setting } end
				end
				for _, own in ipairs(kinds) do
					if own.other.action == id then
						local out = { label = own.kind.label, is_now = usual == own.other, set = function()
							for _, each in ipairs(kinds) do each.setting.set(each == own and each.kind.value or each.kind.back) end
						end } --: is(out, way.Default)
						return out
					end
				end
				for _, one in ipairs(offered) do if one.action == id then return nil end end
				-- A view of `inner`: no Other is the usual one then, and of several views `inner` says which is.
				local inner_of = first.default_of
				local inner, specific = inner_of and inner_of(id), kinds[1]
				if not inner and (id ~= o.back or not specific) then return nil end
				local out = { label = inner and inner.label or specific and specific.kind.label or "", is_now = usual == nil and (inner == nil or inner.is_now), set = function()
					for _, each in ipairs(kinds) do each.setting.set(each.kind.back) end
					if inner then inner.set() end
				end } --: is(out, way.Default)
				return out
			end } --: is(view, way.View)
			take_tools = function() view.tools = now.tools end
			local function put(new)
				--: is(new, way.View)
				now = new
				view.about, view.zoom, view.says, view.notes, view.choosers, view.shape, view.given, view.behind = new.about, new.zoom, new.says, new.notes, new.choosers, new.shape, new.given, new.behind
				view.mode, view.is_shaped, view.takes, view.tools, view.again, view.reload, view.is_paper, view.text = new.mode, new.is_shaped, new.takes, new.tools, new.again, new.reload, new.is_paper, new.text
				view.things, view.is_place, view.places, view.find_in_files, view.point = new.things, new.is_place, new.places, new.find_in_files, new.point
				view.history, view.is_shared, view.cancel, view.label, view.toolbars, view.hold, view.keep_still = new.history, new.is_shared, new.cancel, new.label, new.toolbars, new.hold, new.keep_still
			end
			local function switch(new, other)
				--: is(new, way.View); is(other, Optional(Other))
				local of_window = around.window_size
				if of_window then
					local w, h = of_window()
					local wide, high = now.size(room_w, room_h)
					if w > 0 and h > 0 and wide and high then left[key()] = { w = w, h = h, wide = wide, high = high } end
				end
				around.edited(false)
				shown = other
				put(new)
				local field = new.text and new.text()
				if field then field:ask() end
				noted:wrote("")
				around.keep()
			end
			-- done(): it's shown, or it's said why it isn't.
			local function show_other(other, done)
				--: is(other, Optional(Other)); is(done, Function({}, {}))
				local shares = other and other.shares or shown and shown.shares
				if shares and unsaved_of(now) then
					around.say(other and other.blocked or shown and shown.blocked or "")
					return done()
				end
				went_back = other == nil
				local own = other and opened[other.as]
				if not other or own then
					-- What was saved since.
					local new = own or first
					new.looked()
					switch(new, other)
					return done()
				end
				if is_opening then return done() end
				is_opening = true
				other.open(around, function(new)
					is_opening = false
					if not new then
						around.say(other.cant)
						return done()
					end
					if is_closed then
						new.close(way.nothing)
						return done()
					end
					opened[other.as] = new
					switch(new, other)
					done()
				end)
			end
			--: is_function(show_other, { Optional(Other), Function({}, {}) }, {})
			show = show_other
			put(first)
			local saved = around.saved
			local fields = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(fields, Map(String, json.Json))
			went_back = fields.went_back == true
			for _, one in ipairs(offered) do
				local first_of = one.first
				if fields.as == one.as or fields.as == nil and not went_back and first_of and first_of(around) then
					-- Before the window is told, so that it never shows the first view in between.
					return one.open(around, function(new)
						if new then
							opened[one.as], shown = new, one
							put(new)
						end
						told(view)
					end)
				end
			end
			told(view)
		end
		--: is_function(made, { way.View, List(Other) }, {})
		inner.open(around, function(view)
			if not view then return told(nil) end
			around.begins(function(begins)
				if begins.is ~= "done" then return told(view) end
				local offered = {} --: is(offered, List(Other))
				local function ask(i)
					--: is(i, Number)
					local one = o.others[i]
					if not one then
						if #offered > 0 then made(view, offered) else told(view) end
						return
					end
					one.offers(around, begins.value, function(is_offered)
						if is_offered then offered[#offered + 1] = one end
						ask(i + 1)
					end)
				end
				--: is_function(ask, { Number }, {})
				ask(1)
			end)
		end)
	end
	local own = { id = inner.id, shows = inner.shows, open = open, small = inner.small, keeps_small = inner.keeps_small, asked = inner.asked } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { way.Way, Options }, { way.Way })

return M
