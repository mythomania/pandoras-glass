-- Shows a PDF file as its pages. If its reader isn't there yet, it says so and offers to download it.
--
--   ways.new(opener) -> a Way
--   Opener: everything.opening_pdf for windows
--     state() -> "ready", "missing", "fetching", or "none": there is none for this computer; and why it couldn't be downloaded. about(): from where it comes, and how large it is. fetch(), stop()
--     changes: "" when that has changed
--     open(around, password, told): told(opened), or told(nil, why, needs_password). small(side, told, of): as Way's
--   Opened: document: a pdf.pdf Document. shown: pdf.view's View, or what does the same in a page
local bars = require("ui.bar")
local changes = require("things.changes")
local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local looks = require("ui.looks")
local pdfs = require("pdf.pdf")
local searching = require("ui.search")
local shown = require("ui.shown")
local texts = require("unicode.texts")
local things = require("ui.things")
local way = require("everything.way")

local M = {}

-- own_scale: the one that the person has chosen; nil: as wide as the window.
--: Shown = { element = Method({ String, Boolean }, { elements.Element }), bar = bars.Bar, searched = Optional(searching.Searched), is_still = Optional(Boolean), changes = changes.Changes, ask = Method({}, {}), zoom = Method({ Optional(Number) }, {}), own_scale = Optional(Number), set_scale = Method({ Optional(Number) }, {}),
--:     page = Method({}, { Number }), go = Method({ Number, Number }, {}), follow_target = Method({ pdfs.Target }, {}), close = Method({}, {}) }
--: extends(Shown, shown.Shown)
--: Opened = { document = pdfs.Document, shown = Shown }
--: About = { host = String, bytes = Number }
--: Opener = { changes = changes.Changes, state = Function({}, { String, Optional(String) }), about = Function({}, { Optional(About) }), fetch = Function({}, {}), stop = Function({}, {}),
--:     open = Function({ way.Around, Optional(String), Function({ Optional(Opened), Optional(String), Optional(Boolean) }, {}) }, {}), small = Function({ Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) }

-- Logical pixels: the window at opening, if there's room, and while it only says something. A point is 4/3 of one at 100 %.
local MOST_WIDE, MOST_HIGH, SAYS_W, SAYS_H, BESIDE = 900, 1000, 440, 160, 24
local PIXELS_PER_POINT = 4 / 3

local SAYS, ROW = { across = 1, down = 0.75, lay = { kind = "down", gap = 0.625 } }, { lay = { kind = "across", gap = 0.375 } } --: is(SAYS, looks.Rule); is(ROW, looks.Rule)

local function is_pdf(name)
	--: is(name, String)
	return texts.fold(name):find("%.pdf$") ~= nil
end
--: is_function(is_pdf, { String }, { Boolean })

function M.new(opener)
	--: is(opener, Opener)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		if not is_pdf(around.thing.name) then return told(nil) end
		if opener.state() == "none" then
			around.refuse("PDF files can't be shown on this computer yet.")
			return told(nil)
		end
		local noted, saved = changes.new(), around.saved
		local before = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(before, Map(String, json.Json))
		local kept_scale = before.scale
		local scale_before = type(kept_scale) == "number" and kept_scale or nil --: is(scale_before, Optional(Number))
		-- entries: its outline, once it's known. needs_password: it was asked for one. is_wrong: the one that was given isn't it.
		local opened, trouble, needs_password, is_wrong, is_opening, is_closed, entries = nil, nil, false, false, false, false, {}
		--: is(opened, Optional(Opened)); is(trouble, Optional(String)); is(needs_password, Boolean); is(is_wrong, Boolean); is(is_opening, Boolean); is(is_closed, Boolean); is(entries, List(pdfs.Entry))
		local function begin(password, done)
			--: is(password, Optional(String)); is(done, Function({}, {}))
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
				noted:wrote("")
				done()
			end)
		end
		--: is_function(begin, { Optional(String), Function({}, {}) }, {})
		local function size(w, h)
			--: is(w, Optional(Number)); is(h, Optional(Number))
			local now = opened
			if not now then return SAYS_W, SAYS_H end
			local wide, high = now.document.size(1)
			local scale = math.min(PIXELS_PER_POINT, (math.min(MOST_WIDE, w or MOST_WIDE) - BESIDE) / wide)
			return math.floor(wide * scale + BESIDE), math.floor(math.min(MOST_HIGH, h or MOST_HIGH, high * scale + BESIDE))
		end
		--: is_function(size, { Optional(Number), Optional(Number) }, { Number, Number })
		-- In a window that only had something to say before, which is too small for a page.
		local function begin_here(password)
			--: is(password, Optional(String))
			begin(password, function()
				local make_room = around.make_room
				if opened and make_room then make_room(size(nil, nil)) end
			end)
		end
		local function saying(sheet)
			--: is(sheet, looks.Sheet)
			local state, why = opener.state()
			local out, about = {}, opener.about() --: is(out, List(things.Thing))
			local function say(key, text)
				--: is(key, String); is(text, String)
				out[#out + 1] = { kind = "text", key = key, live = "status", text = text }
			end
			local function button(key, text, press)
				--: is(key, String); is(text, String); is(press, Function({}, {}))
				-- In a row, so that it isn't wider than its text.
				out[#out + 1] = { kind = "group", key = key .. " row", look = ROW, children = { { kind = "button", key = key, look = sheet.choice, text = text, press = press } } }
			end
			if trouble then say("trouble", trouble)
			elseif state == "missing" and about then
				if why then say("why", why) end
				say("missing", ("Opening PDF files needs a component from %s (%.0f MB)."):format(about.host, about.bytes / 1e6))
				button("download", why and "Try Again" or "Download", opener.fetch)
			elseif state == "fetching" then
				say("fetching", "Downloading…")
				button("stop", "Cancel", opener.stop)
			elseif needs_password then
				local field = around.kept:field("pdf password", { password = true, now_ms = around.now_ms })
				local function try()
					local password = field:text()
					-- If it's wrong, the next one replaces it.
					field:select(0, field:size())
					begin_here(password)
				end
				say("password", is_wrong and "The password is incorrect." or "This file is protected with a password.")
				out[#out + 1] = { kind = "field", key = "password field", label = "Password", field = field, done = function(how) if how == "enter" then try() end end }
				button("open", "Open", try)
			end
			return out
		end
		--: is_function(saying, { looks.Sheet }, { List(things.Thing) })

		local view = { page = function()
			noted:read("")
			local now, sheet = opened, around.seen("pdf", around.thing).document.sheet
			local name = around.thing.name
			if now then return { title = name, look = sheet, top = {}, main = { kind = "document", key = "pdf", document = "pdf", label = name } } end
			-- It was downloaded, for this window or another one.
			if not is_opening and not trouble and not needs_password and opener.state() == "ready" then around.timers:after(0, function() begin_here(nil) end) end
			return { title = name, look = sheet, top = {}, main = { kind = "group", key = "says", look = SAYS, children = saying(sheet) } }
		end, documents = function()
			local now = opened
			if not now then error("no document is open", 0) end
			return now.shown
		end, size = size, close = function(done)
			is_closed = true
			local now = opened
			if now then now.shown:close() end
			done()
		end, out = function()
			local now = opened
			local scale = nil --: is(scale, Optional(Number))
			if now then scale = now.shown.own_scale else scale = scale_before end
			if not scale then return nil end
			return { is = "object", fields = { scale = scale } }
		end, actions = function()
			noted:read("")
			local now, ask = opened, around.ask_text
			if not now or not ask then return {} end
			return { { id = "go_to_page", needs = {}, run = function(_, context)
				ask("Page (1 to " .. ("%d"):format(now.document.count) .. ")", ("%d"):format(now.shown:page()), nil, function(text)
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
			noted:read("")
			local now = opened
			if not now then return nil, false end
			now.shown.changes:read("")
			return ("%d / %d"):format(now.shown:page(), now.document.count), false
		end, zoom = function(by)
			local now = opened
			if now then now.shown:zoom(by) end
			around.keep()
		end, is_paper = true, looked = way.nothing } --: is(view, way.View)
		if opener.state() ~= "ready" then return told(view) end
		begin(nil, function() told(view) end)
	end
	local function small(_, _, side, told, of)
		--: is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		if not is_pdf(of.name) then return told(nil) end
		opener.small(side, told, of)
	end
	local own = { id = "pdf", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { Opener }, { way.Way })

return M
