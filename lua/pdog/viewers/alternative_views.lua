-- A Way for things that can be shown in more than one way: `inner` shows them first, an action for each other view shows that one in the same window, and another
-- action goes back. pdog.viewers.text_alternative is this with the text as the only other view.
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
local changes = require("object_store.change_tracking")
local invoking = require("actions.action")
local json = require("web.json")
local text_files = require("pdog.text_files")
local texts = require("unicode.text_operations")
local way = require("pdog.viewer")

-- The entry of the setting `default_view` that says whether files of a kind open in an Other's view. id: the entry's. value: what it has if they do; if they
-- open as `inner` shows them, the entry is taken out. label: the kind, as in "Always open SVG files as…"
--: Kind = {
--:   id = String,
--:   value = String,
--:   label = String,
--: }
local AlternativeView = {} --: is_interface(AlternativeView)
AlternativeView.view_id = {} --: is_interface_field(AlternativeView.view_id, String)
AlternativeView.action = {} --: is_interface_field(AlternativeView.action, String)
function AlternativeView.open(viewer_context, on_view_opened)
	--: is(viewer_context, way.ViewerContext); is(on_view_opened, Function({ Optional(way.View) }, {}))
	--: returns()
end
function AlternativeView.offers(viewer_context, file_beginning, on_offer_decided)
	--: is(viewer_context, way.ViewerContext); is(file_beginning, String); is(on_offer_decided, Function({ Boolean }, {}))
	--: returns()
end
AlternativeView.shares = {} --: is_interface_field(AlternativeView.shares, Boolean)
AlternativeView.blocked = {} --: is_interface_field(AlternativeView.blocked, String)
AlternativeView.cant = {} --: is_interface_field(AlternativeView.cant, String)
AlternativeView.is_initial_view = {} --: is_interface_field(AlternativeView.is_initial_view, Optional(Function({ way.ViewerContext }, { Boolean })))
AlternativeView.kind = {} --: is_interface_field(AlternativeView.kind, Optional(Function({ way.ViewerContext }, { Optional(Kind) })))

--: Options = {
--:   alternative_views = List(AlternativeView),
--:   return_action_id = String,
--: }

local M = {}

function M.text(text, kind, first)
	--: is(text, way.Viewer); is(kind, Optional(Function({ way.ViewerContext }, { Optional(Kind) }))); is(first, Optional(Function({ way.ViewerContext }, { Boolean })))
	--: returns(AlternativeView)
	local own = { view_id = "text", action = "as_text", open = text.open, offers = function(_, begins, hear) hear(text_files.recognized(begins, "", way.BEGINS) ~= nil) end, shares = true,
		blocked = "Save or discard the changes first.", cant = "This file can't be shown as text.", is_initial_view = first, kind = kind } --: is(own, AlternativeView)
	return own
end

-- What the view of an Other that doesn't share saved, for it to open with; also.new keeps it under `as`.
-- Such a view also takes around.kept:under(as): with the window's names it would be given the text field of
-- the views that show the file itself, and with it their unsaved text.
function M.saved_of(around, as)
	--: is(around, way.ViewerContext); is(as, String)
	--: returns(Optional(json.Json))
	local saved = around.saved_state
	return type(saved) == "table" and saved.discriminator == "object" and saved.fields[as] or nil
end

function M.new(inner, o)
	--: is(inner, way.Viewer); is(o, Options)
	--: returns(way.Viewer)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local function made(first, offered)
			--: is(first, way.View); is(offered, List(AlternativeView))
			--: returns()
			-- opened: the other views that were shown, by `as`. shown: the Other whose view is seen; nil: that of `inner`.
			local opened, now, noted, is_closed, is_opening = {}, first, changes.create_change_log(), false, false --: is(opened, Map(String, way.View)); is(now, way.View)
			local shown, went_back = nil, false --: is(shown, Optional(AlternativeView))
			local function all()
				--: returns(List(way.View))
				local out = { first } --: is(out, List(way.View))
				for _, one in ipairs(offered) do out[#out + 1] = opened[one.view_id] end
				return out
			end
			local function unsaved_of(one)
				--: is(one, Optional(way.View))
				--: returns(Boolean)
				local own = one and one.unsaved
				return own ~= nil and own()
			end
			local show = nil --: is(show, Optional(Function({ Optional(AlternativeView), Function({}, {}) }, {})))
			-- How large the window was when each was left, and how large it had asked to be, so that it's as large again after going back.
			local left = {} --: is(left, Map(String, { w = Number, h = Number, wide = Number, high = Number }))
			local room_w, room_h = nil, nil --: is(room_w, Optional(Number)); is(room_h, Optional(Number))
			local function key()
				--: returns(String)
				return shown and shown.view_id or "first"
			end
			-- A view with an own text or table exchanges its tools itself when it goes from one to the other.
			local take_tools = function() end --: is(take_tools, Function({}, {}))
			-- What draws the window takes `large`, `pictures` and `documents` once. Everything else is read from the view when it's needed.
			local view = { find_large_image = function(name)
				noted:record_read("")
				local own = now.find_large_image
				return own and own(name) or nil
			end, pictures = function(name)
				noted:record_read("")
				local own = now.pictures
				return own and own(name) or nil
			end, documents = function(name)
				noted:record_read("")
				local own = now.documents
				if not own then error("the view has no document " .. name, 0) end
				return own(name)
			end, begins_editing = first.begins_editing, page = function()
				noted:record_read("")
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
					--: returns()
					local one = rest[i]
					if one then one.close(function() next_(i + 1) end) else done() end
				end
				next_(1)
			end, closing = function()
				for _, one in ipairs(all()) do
					local own = one.closing
					if own then own() end
				end
			end, unsaved = function()
				noted:record_read("")
				for _, one in ipairs(all()) do if unsaved_of(one) then return true end end
				return false
			end, serialize_state = function()
				local fields = {} --: is(fields, Map(String, json.Json))
				local function add(one)
					--: is(one, way.View)
					--: returns()
					local out = one.serialize_state()
					if type(out) == "table" and out.discriminator == "object" then for name, value in pairs(out.fields) do fields[name] = value end else end
				end
				add(first)
				for _, one in ipairs(offered) do
					local own = opened[one.view_id]
					if own and one.shares then add(own) elseif own then fields[one.view_id] = own.serialize_state() end
				end
				local other = shown
				if other then fields.as = other.view_id end
				if went_back then fields.went_back = true end
				return { discriminator = "object", fields = fields }
			end, actions = function()
				noted:record_read("")
				take_tools()
				local out, has = {}, {} --: is(out, List(invoking.Action)); is(has, Set(String))
				-- A view that doesn't share shows something made of the file, as the card's document. Its own "as_…" actions
				-- would show that in another way, so "Show as text" there would be the text that was made. In their place
				-- are those of `inner`'s view, which then also go back to it: "Show as text" is the file's text.
				local is_made = shown ~= nil and not shown.shares
				for _, one in ipairs(now.actions()) do
					if not (is_made and texts.starts_with(one.id, "as_")) then out[#out + 1], has[one.id] = one, true end
				end
				if is_made then
					for _, one in ipairs(first.actions()) do
						local run = one.run
						if texts.starts_with(one.id, "as_") and not has[one.id] then
							has[one.id] = true
							out[#out + 1] = { id = one.id, required_parameters = one.required_parameters, run = function(given, context)
								local go = show
								if go then go(nil, way.do_nothing) end
								return run(given, context)
							end }
						end
					end
				end
				local function add(id, other)
					--: is(id, String); is(other, Optional(AlternativeView))
					--: returns()
					-- A view's own action of that name comes first, as "Show as text" of a document.
					if has[id] then return end
					has[id] = true
					-- It's over once the view is shown, or once it's said why it isn't: whoever opens the thing in this view waits for that (thing_window's Wanted).
					out[#out + 1] = { id = id, required_parameters = {}, run = function(_, context)
						local go = show
						if go then go(other, context.finish) else context.finish() end
					end }
				end
				if shown then add(o.return_action_id, nil) end
				for _, one in ipairs(offered) do if one ~= shown then add(one.action, one) end end
				return out
			end, check_for_changes = function() for _, one in ipairs(all()) do one.check_for_changes() end end, shows_as = function()
				local other, inner_shows = shown, first.shows_as
				return other and other.action or inner_shows and inner_shows() or o.return_action_id
			end, default_of = function(id)
				local setting_of = around.view_setting
				if not setting_of then return nil end
				-- usual: the Other that the settings open the thing with. kinds: the settings that say so, of the Others it has.
				local usual, kinds = nil, {} --: is(usual, Optional(AlternativeView)); is(kinds, List({ other = AlternativeView, kind = Kind, setting = way.ViewSetting }))
				for _, one in ipairs(offered) do
					local first_of, kind_of = one.is_initial_view, one.kind
					if not usual and first_of and first_of(around) then usual = one end
					local kind = kind_of and kind_of(around)
					local setting = kind and setting_of(kind.id)
					if kind and setting then kinds[#kinds + 1] = { other = one, kind = kind, setting = setting } end
				end
				for _, own in ipairs(kinds) do
					if own.other.action == id then
						local out = { label = own.kind.label, is_now = usual == own.other, set = function()
							for _, each in ipairs(kinds) do each.setting.set(each == own and each.kind.value or nil) end
						end } --: is(out, way.Default)
						return out
					end
				end
				for _, one in ipairs(offered) do if one.action == id then return nil end end
				-- A view of `inner`: no Other is the usual one then, and of several views `inner` says which is.
				local inner_of = first.default_of
				local inner, specific = inner_of and inner_of(id), kinds[1]
				if not inner and (id ~= o.return_action_id or not specific) then return nil end
				local out = { label = inner and inner.label or specific and specific.kind.label or "", is_now = usual == nil and (inner == nil or inner.is_now), set = function()
					for _, each in ipairs(kinds) do each.setting.set(nil) end
					if inner then inner.set() end
				end } --: is(out, way.Default)
				return out
			end } --: is(view, way.View)
			take_tools = function() view.tools = now.tools end
			-- A view made from the file, such as a rendered document, hides changes that another view has: a copy still contains them.
			local function tell_shown_or_unsaved_content()
				--: returns(Optional(way.Given))
				local tell_shown = now.given
				local shown_content = tell_shown and tell_shown()
				if shown_content then return shown_content end
				for _, one in ipairs(all()) do
					local tell_unsaved = one.given
					if unsaved_of(one) and tell_unsaved then return tell_unsaved() end
				end
				return nil
			end
			local function put(new)
				--: is(new, way.View)
				--: returns()
				now = new
				view.about, view.zoom, view.get_status_message, view.notes, view.choosers, view.shape, view.given, view.behind = new.about, new.zoom, new.get_status_message, new.notes, new.choosers, new.shape, tell_shown_or_unsaved_content, new.behind
				view.mode, view.is_shaped, view.takes, view.tools, view.again, view.reload, view.is_paper, view.text = new.mode, new.is_shaped, new.takes, new.tools, new.again, new.reload, new.is_paper, new.text
				view.things, view.is_place, view.places, view.find_in_files, view.point = new.things, new.is_place, new.places, new.find_in_files, new.point
				view.history, view.is_shared, view.cancel, view.label, view.toolbars, view.hold, view.set_automatic_movement_paused = new.history, new.is_shared, new.cancel, new.label, new.toolbars, new.hold, new.set_automatic_movement_paused
				view.key_moved, view.uses_key = new.key_moved, new.uses_key
			end
			local function switch(new, other)
				--: is(new, way.View); is(other, Optional(AlternativeView))
				--: returns()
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
				if field then field:request_focus() end
				noted:record_change("")
				around.on_state_changed()
			end
			-- done(): it's shown, or it's said why it isn't.
			local function show_other(other, done)
				--: is(other, Optional(AlternativeView)); is(done, Function({}, {}))
				--: returns()
				local shares = other and other.shares or shown and shown.shares
				if shares and unsaved_of(now) then
					around.show_message(other and other.blocked or shown and shown.blocked or "")
					return done()
				end
				went_back = other == nil
				local own = other and opened[other.view_id]
				if not other or own then
					-- What was saved since.
					local new = own or first
					new.check_for_changes()
					switch(new, other)
					return done()
				end
				if is_opening then return done() end
				is_opening = true
				other.open(around, function(new)
					is_opening = false
					if not new then
						around.show_message(other.cant)
						return done()
					end
					if is_closed then
						new.close(way.do_nothing)
						return done()
					end
					opened[other.view_id] = new
					switch(new, other)
					done()
				end)
			end
			show = show_other
			put(first)
			local saved = around.saved_state
			local fields = type(saved) == "table" and saved.discriminator == "object" and saved.fields or {} --: is(fields, Map(String, json.Json))
			went_back = fields.went_back == true
			for _, one in ipairs(offered) do
				local first_of = one.is_initial_view
				if fields.as == one.view_id or fields.as == nil and not went_back and first_of and first_of(around) then
					-- Before the window is told, so that it never shows the first view in between.
					return one.open(around, function(new)
						if new then
							opened[one.view_id], shown = new, one
							put(new)
						end
						told(view)
					end)
				end
			end
			told(view)
		end
		inner.open(around, function(view)
			if not view then return told(nil) end
			around.begins(function(begins)
				if begins.discriminator ~= "done" then return told(view) end
				local offered = {} --: is(offered, List(AlternativeView))
				local function ask(i)
					--: is(i, Number)
					--: returns()
					local one = o.alternative_views[i]
					if not one then
						if #offered > 0 then made(view, offered) else told(view) end
						return
					end
					one.offers(around, begins.value, function(is_offered)
						if is_offered then offered[#offered + 1] = one end
						ask(i + 1)
					end)
				end
				ask(1)
			end)
		end)
	end
	local own = { id = inner.id, supported_type_name = inner.supported_type_name, open = open, create_thumbnail = inner.create_thumbnail, keeps_small = inner.keeps_small, on_demand_options = inner.on_demand_options } --: is(own, way.Viewer)
	return own
end

return M
