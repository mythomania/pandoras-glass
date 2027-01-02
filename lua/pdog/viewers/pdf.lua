-- Shows a PDF file as its pages. If its reader isn't there yet, it says so and offers to download it.
--
--   ways.new(opener) -> a Way
--   Opener: pdog.opening_pdf for windows
--     state() -> "ready", "missing", "fetching", or "none": there is none for this computer; and why it couldn't be downloaded. about(): from where it comes, and how large it is. fetch(), stop()
--     changes: "" when that has changed
--     open(around, password, told): told(opened), or told(nil, why, needs_password). small(side, told, of): as Way's
--   Opened: document: a pdf.pdf Document. shown: pdf.view's View, or what does the same in a page
local bars = require("ui.bar")
local changes = require("object_store.change_tracking")
local elements = require("ui.elements")
local invoking = require("actions.action")
local json = require("web.json")
local looks = require("ui.style_sheets")
local pdfs = require("pdf.pdf")
local searching = require("ui.search")
local shown = require("ui.window_renderer")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")
local way = require("pdog.viewer")

local M = {}

-- own_scale: the one that the person has chosen; nil: as wide as the window.
--: Shown = { create_element = Method({ String, Boolean }, { elements.Element }), scroll_bar_state = bars.ScrollBarState, searchable_content = Optional(searching.SearchableContent), has_fixed_size = Optional(Boolean), changes = changes.ChangeLog, ask = Method({}, {}), zoom = Method({ Optional(Number) }, {}), own_scale = Optional(Number), set_scale = Method({ Optional(Number) }, {}),
--:     page = Method({}, { Number }), go = Method({ Number, Number }, {}), follow_target = Method({ pdfs.Target }, {}), close = Method({}, {}) }
--: extends(Shown, shown.DocumentView)
--: Opened = { document = pdfs.Document, shown = Shown }
--: About = { host = String, bytes = Number }
local Opener = {} --: is_interface(Opener)
Opener.changes = {} --: is_interface_field(Opener.changes, changes.ChangeLog)
function Opener.state()
	--: returns(String, Optional(String))
end
function Opener.about()
	--: returns(Optional(About))
end
function Opener.fetch()
	--: returns()
end
function Opener.stop()
	--: returns()
end
function Opener.open(viewer_context, document_password, on_document_opened)
	--: is(viewer_context, way.ViewerContext); is(document_password, Optional(String)); is(on_document_opened, Function({ Optional(Opened), Optional(String), Optional(Boolean) }, {}))
	--: returns()
end
function Opener.small(max_size_px, on_thumbnail_created, thumbnail_request)
	--: is(max_size_px, Number); is(on_thumbnail_created, Function({ Optional(way.Thumbnail) }, {})); is(thumbnail_request, way.ThumbnailRequest)
	--: returns()
end

-- Logical pixels: the window at opening, if there's room, and while it only says something. A point is 4/3 of one at 100 %.
local MOST_WIDE, MOST_HIGH, SAYS_W, SAYS_H, BESIDE = 900, 1000, 440, 160, 24
local PIXELS_PER_POINT = 4 / 3


local function is_pdf(name)
	--: is(name, String)
	--: returns(Boolean)
	return texts.lowercase_ascii(name):find("%.pdf$") ~= nil
end

function M.new(opener)
	--: is(opener, Opener)
	--: returns(way.Viewer)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		if not is_pdf(around.resource.name) then return told(nil) end
		if opener.state() == "none" then
			around.refuse("PDF files aren't supported on this computer.")
			return told(nil)
		end
		local noted, saved = changes.create_change_log(), around.saved_state
		local before = type(saved) == "table" and saved.discriminator == "object" and saved.fields or {} --: is(before, Map(String, json.Json))
		local kept_scale = before.scale
		local scale_before = type(kept_scale) == "number" and kept_scale or nil --: is(scale_before, Optional(Number))
		-- entries: its outline, once it's known. needs_password: it was asked for one. is_wrong: the one that was given isn't it.
		local opened, trouble, needs_password, is_wrong, is_opening, is_closed, entries = nil, nil, false, false, false, false, {}
		--: is(opened, Optional(Opened)); is(trouble, Optional(String)); is(needs_password, Boolean); is(is_wrong, Boolean); is(is_opening, Boolean); is(is_closed, Boolean); is(entries, List(pdfs.Entry))
		local function begin(password, done)
			--: is(password, Optional(String)); is(done, Function({}, {}))
			--: returns()
			if is_opening or opened then return end
			is_opening = true
			opener.open(around, password, function(new, why, wants)
				is_opening = false
				if is_closed then
					if new then new.shown:close() end
					return
				end
				if new then
					opened, trouble, needs_password = new, nil, false
					if scale_before then new.shown:set_scale(scale_before) end
					new.document.outline(function(all) if all then entries = all end end)
					new.shown:ask()
				elseif wants then
					is_wrong = password ~= nil
					needs_password = true
				else trouble = "Can't show this PDF file: " .. (why or "it can't be read") .. "." end
				noted:record_change("")
				done()
			end)
		end
		local function size(w, h)
			--: is(w, Optional(Number)); is(h, Optional(Number))
			--: returns(Number, Number)
			local now = opened
			if not now then return SAYS_W, SAYS_H end
			local wide, high = now.document.size(1)
			local scale = math.min(PIXELS_PER_POINT, (math.min(MOST_WIDE, w or MOST_WIDE) - BESIDE) / wide)
			return math.floor(wide * scale + BESIDE), math.floor(math.min(MOST_HIGH, h or MOST_HIGH, high * scale + BESIDE))
		end
		-- In a window that only had something to say before, which is too small for a page.
		local function begin_here(password)
			--: is(password, Optional(String))
			--: returns()
			begin(password, function()
				local make_room = around.make_room
				if opened and make_room then make_room(size(nil, nil)) end
			end)
		end
		local function saying(sheet)
			--: is(sheet, looks.StyleSheet)
			--: returns(List(things.PageElement))
			local state, why = opener.state()
			local out, about = {}, opener.about() --: is(out, List(things.PageElement))
			local function say(key, text)
				--: is(key, String); is(text, String)
				--: returns()
				out[#out + 1] = { discriminator = "text", key = key, live_region_politeness = "status", text = text }
			end
			local function button(key, text, press)
				--: is(key, String); is(text, String); is(press, Function({}, {}))
				--: returns()
				-- In a row, so that it isn't wider than its text.
				out[#out + 1] = { discriminator = "group", key = key .. " row", style_rule = sheet.buttons, children = { { discriminator = "button", key = key, style_rule = sheet.choice, text = text, press = press } } }
			end
			if trouble then say("trouble", trouble)
			elseif state == "missing" and about then
				if why then say("why", why) end
				say("missing", ("Opening PDF files requires PDFium, downloaded from %s (%.0f MB)."):format(about.host, about.bytes / 1e6))
				button("download", why and "Try again" or "Download", opener.fetch)
			elseif state == "fetching" then
				say("fetching", "Downloading…")
				button("stop", "Cancel", opener.stop)
			elseif needs_password then
				local field = around.kept:get_text_field("pdf password", { is_password = true, now_ms = around.now_ms })
				local function try()
					local password = field:get_text()
					-- If it's wrong, the next one replaces it.
					field:select(0, field:get_byte_count())
					begin_here(password)
				end
				say("password", is_wrong and "The password is incorrect." or "This file is protected with a password.")
				out[#out + 1] = { discriminator = "field", key = "password field", accessible_name = "Password", text_field = field, on_editing_ended = function(how) if how == "enter" then try() end end }
				button("open", "Open", try)
			end
			return out
		end

		local view = { page = function()
			noted:record_read("")
			local now, sheet = opened, around.get_theme("pdf", around.resource).document.sheet
			local name = around.resource.name
			if now then return { title = name, style_sheet = sheet, header_elements = {}, main_element = { discriminator = "document", key = "pdf", document_name = "pdf", accessible_name = name } } end
			-- It was downloaded, for this window or another one.
			if not is_opening and not trouble and not needs_password and opener.state() == "ready" then around.timers:schedule_after(0, function() begin_here(nil) end) end
			return { title = name, style_sheet = sheet, header_elements = {}, main_element = { discriminator = "group", key = "says", style_rule = sheet.says, children = saying(sheet) } }
		end, documents = function()
			local now = opened
			if not now then error("no document is open", 0) end
			return now.shown
		end, size = size, close = function(done)
			is_closed = true
			local now = opened
			if now then now.shown:close() end
			done()
		end, serialize_state = function()
			local now = opened
			local scale = nil --: is(scale, Optional(Number))
			if now then scale = now.shown.own_scale else scale = scale_before end
			if not scale then return nil end
			return { discriminator = "object", fields = { scale = scale } }
		end, actions = function()
			noted:record_read("")
			local now, ask = opened, around.ask_text
			if not now or not ask then return {} end
			return { { id = "go_to_page", required_parameters = {}, run = function(_, context)
				ask("Page (1–" .. ("%d"):format(now.document.count) .. ")", ("%d"):format(now.shown:page()), nil, function(text)
					local page = tonumber(text)
					if page then now.shown:go(math.floor(page), 0) end
				end)
				context.finish()
			end } }
		end, places = function()
			local out, now = {}, opened --: is(out, List(way.Place))
			for i, entry in ipairs(now and entries or {}) do
				local target = entry.target
				if target and now then out[#out + 1] = { key = "entry " .. i, label = entry.title, note = "Heading", go = function() now.shown:follow_target(target) end } end
			end
			return out
		end, notes = function()
			noted:record_read("")
			local now = opened
			if not now then return nil, false end
			now.shown.changes:record_read("")
			return ("%d / %d"):format(now.shown:page(), now.document.count), false
		end, zoom = function(by)
			local now = opened
			if now then now.shown:zoom(by) end
			around.on_state_changed()
		end, is_paper = true, check_for_changes = way.do_nothing } --: is(view, way.View)
		if opener.state() ~= "ready" then return told(view) end
		begin(nil, function() told(view) end)
	end
	local function small(_, _, side, told, of)
		--: is(side, Number); is(told, Function({ Optional(way.Thumbnail) }, {})); is(of, way.ThumbnailRequest)
		--: returns()
		if not is_pdf(of.name) then return told(nil) end
		opener.small(side, told, of)
	end
	local own = { id = "pdf", supported_type_name = "files.file.File", open = open, create_thumbnail = small } --: is(own, way.Viewer)
	return own
end

return M
