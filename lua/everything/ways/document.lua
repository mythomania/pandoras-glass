-- Shows a document formatted (Markdown, HTML, Org, DOCX and EPUB), and those that are written as text also as that. The text, its undo steps and saving are those of the Way for texts, whose View this one wraps.
--
--   document({ text, drawing, view_of, web }) -> a Way. drawing: { draw, glance, reads }
--     web: what may be loaded from the web (everything.web_access), by the thing at an address; nil: nothing is. has_file(at): whether something can be remembered for it alone. is_general: whether also for all files.
--       allow(at, scope, address, done), forget(at, done): done(why). has_own(at) text: everything.ways.text's Way. view_of("markdown"), or another format: "formatted" or "text", as set by the user; nil: formatted, unless the file is large. What was selected for a
--     file is stored with its window
--     draw(around, offer, place) -> a Drawn: everything.drawn_document in windows, page/everything/drawing_documents.js in a page. offer(address): somebody pressed what stands instead of a picture on the web. place: for one that is a part of a window, as a cell: the name under which it keeps where it is scrolled to, and it has no space around it; nil: it is the window's
--     reads: it reads files that aren't text itself, and gets "" as their content
--     glance(content, format, told, of): of: whose content it is. told(a preview of a document of which this is the beginning, or all for those that aren't text), or told(nil) if there's nothing to see; nil: previews show the text
--   Drawn:
--     shown: the content of the `document` element. show(content, format, ready): this is the document now, in the format with this id. What is read and what is selected stay where they are. ready(nil) runs later, once it can be seen, or ready(why) if it can't be read, unless another one is shown first
--     wear(document, scale): how it looks (everything.seen). ask(): it wants the keyboard
--     high(wide): about how high the document is, at most `most`, in logical pixels; nil: not known
--     headings(), go(id). place(told): told(the part of the text that is read now), or never
--     load(is_once): what may be loaded has changed. is_once: all pictures may, as long as this is open
--     close()
local seens = require("everything.seen")
local shown = require("ui.shown")
local texts = require("unicode.texts")

local fields = require("ui.field")
local formatted = require("everything.formatted")
local invoking = require("actions.invoking")
local json = require("web.json")
local pieces = require("text.pieces")
local results = require("results")
local things = require("ui.things")

local typing = require("ui.typing")
local changes = require("things.changes")
local way = require("everything.way")
local looks = require("ui.looks")
local scopes = require("everything.web_scopes")

local M = {}

--: Ready = Function({ Optional(String) }, {})
--: extends(scopes.Done, Ready)
--: Heading = { level = Number, name = String, id = String }
--: Drawn = { shown = shown.Shown, show = Function({ String, String, Ready }, {}), wear = Function({ seens.Document, Number }, {}), ask = Function({}, {}), high = Function({ Number, Number }, { Optional(Number) }), headings = Function({}, { List(Heading) }), go = Function({ String }, {}), place = Function({ Function({ fields.Place }, {}) }, {}), load = Function({ Boolean }, {}), close = Function({}, {}) }
--: Web = { has_file = Function({ String }, { Boolean }), is_general = Boolean, allow = Function({ String, scopes.Scope, String, scopes.Done }, {}), has_own = Function({ String }, { Boolean }), forget = Function({ String, scopes.Done }, {}) }
-- version(): another number once another content was read.
--: Packed = { view = way.View, content = Function({}, { String }), version = Function({}, { Number }) }
--: Glance = Function({ String, String, Function({ Optional(way.Small) }, {}), way.SmallOf }, {})
--: Drawing = { draw = Function({ way.Around, Function({ String }, {}), Optional(String) }, { Drawn }), glance = Optional(Glance), reads = Optional(Boolean) }
--: Options = { text = way.Way, drawing = Drawing, view_of = Function({ String }, { Optional(String) }), web = Optional(Web), format = Optional(String) }


-- In bytes. Up to here it's shown within about half a second, which grows with the length.
local LARGE = 2 ^ 20
-- What the formats with an entry in the setting `default_view` are called in "Always open … files as…".
local LABELS = { markdown = "Markdown", html = "HTML", org = "Org" } --: is(LABELS, Map(String, String))
-- Logical pixels.
local WIDE, LEAST_HIGH, MOST_HIGH = 720, 160, 800
-- They show something in the text.
local IN_TEXT = { show_changes = true, show_changes_since_commit = true } --: is(IN_TEXT, Set(String))

-- A file that isn't text, as the View that the formatted one wraps. content(): what was read last. nil: it isn't read here.
local function packed(around, content)
	--: is(around, way.Around); is(content, Optional(String))
	local now, noted, version = content, changes.new(), 1
	local name = around.thing.name
	local view = { page = function()
		return { title = name, look = around.seen("text", around.thing).document.sheet, top = {}, main = { kind = "group", key = "nothing", children = {} } }
	end, size = function() return WIDE, MOST_HIGH end, close = function(tell) tell() end, out = function() return { is = "object", fields = {} } end, actions = function() return {} end, looked = way.nothing, reload = function(tell)
		if not now then
			version = version + 1
			noted:wrote("content")
			return tell(nil)
		end
		around.read_again(function(result)
			if result.is ~= "done" then return tell(results.why(result)) end
			if result.value ~= now then
				now, version = result.value, version + 1
				noted:wrote("content")
			end
			tell(nil)
		end)
	end, is_paper = true } --: is(view, way.View)
	return { view = view, content = function() return now or "" end, version = function()
		noted:read("content")
		return version
	end }
end
--: is_function(packed, { way.Around, Optional(String) }, { Packed })

function M.new(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local format = o.format or around.format or formatted.of(around.thing.name)
		if not format then return told(nil) end
		local function wrap(view, bytes)
			--: is(view, Optional(way.View)); is(bytes, Optional(Packed))
			local get_text = view and view.text
			local field = get_text and get_text() or nil
			if not view or not field and not bytes then return told(view) end
			local text, noted, saved, scale = view, changes.new(), around.saved, 1
			local before = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(before, Map(String, json.Json))
			local chosen, kept_scale = nil, before.scale --: is(chosen, Optional(String))
			if before.as == "formatted" or before.as == "text" then chosen = before.as == "text" and "text" or "formatted" end
			if type(kept_scale) == "number" then scale = kept_scale end
			local wanted = chosen or o.view_of(format)
			local is_large = wanted == nil and field ~= nil and field:size() > LARGE
			local is_text = field ~= nil and (wanted == "text" or is_large)
			-- version: what is drawn; worn: how. is_due: it's drawn anew as soon as the page has been described.
			local drawn, version, worn, worn_scale, is_due = nil, nil, nil, 1, false
			local drawn_bytes = 0
			local function is_drawn()
				if field then return version ~= nil and field:is_at(version) end
				return bytes ~= nil and drawn_bytes == bytes.version()
			end
			--: is_function(is_drawn, {}, { Boolean })
			--: is(drawn, Optional(Drawn)); is(version, Optional(pieces.Pieces)); is(worn, Optional(seens.Document)); is(worn_scale, Number); is(is_due, Boolean)
			-- The address of the picture that is asked about.
			local asked, web = nil, o.web --: is(asked, Optional(String))
			local function ask_about(address)
				--: is(address, Optional(String))
				asked = address
				noted:wrote("as")
			end
			--: is_function(ask_about, { Optional(String) }, {})
			local function said(why)
				if why then around.say(why) end
			end
			--: is(said, scopes.Done)
			local function asking(sheet)
				--: is(sheet, looks.Sheet)
				local address, out, choices = asked, {}, {} --: is(out, List(things.Thing)); is(choices, List(things.Thing))
				if not address or not web then return out end
				local host = address:match("^[^/]*//([^/?#]*)") or address
				local function add(key, text_, scope)
					--: is(key, String); is(text_, String); is(scope, Optional(scopes.Scope))
					choices[#choices + 1] = { kind = "button", key = key, look = sheet.choice, text = text_, press = function()
						ask_about(nil)
						local one = drawn
						if not scope then
							if one then one.load(true) end
							return
						end
						web.allow(around.at(), scope, address, function(why)
							said(why)
							if not why and one then one.load(false) end
						end)
					end }
				end
				--: is_function(add, { String, String, Optional(scopes.Scope) }, {})
				add("web_once", "Load once", nil)
				if web.has_file(around.at()) then
					add("web_file", "Always in this file", "file")
					if web.is_general then add("web_folder", "Always in this folder", "folder") end
				end
				if web.is_general then
					add("web_host", "Always from " .. host, "host")
					add("web_everything", "Always from anywhere", "everything")
				end
				choices[#choices + 1] = { kind = "button", key = "web_not", look = sheet.choice, text = "Cancel", press = function() ask_about(nil) end }
				out[#out + 1] = { kind = "text", key = "web", look = sheet.path, text = "Load images from the web? Their servers see your IP address and when you open this file." }
				out[#out + 1] = { kind = "group", key = "web ways", look = sheet.both, children = choices }
				return out
			end
			--: is_function(asking, { looks.Sheet }, { List(things.Thing) })
			local function is_current(document)
				--: is(document, seens.Document)
				return is_drawn() and worn == document and worn_scale == scale
			end
			local function draw(document, ready)
				--: is(document, seens.Document); is(ready, Optional(Ready))
				local one = drawn or o.drawing.draw(around, ask_about)
				drawn = one
				if worn ~= document or worn_scale ~= scale then
					worn, worn_scale = document, scale
					one.wear(document, scale)
				end
				if not is_drawn() then
					local content = ""
					if field then
						version = field:version()
						content = field:text()
					elseif bytes then
						drawn_bytes = bytes.version()
						content = bytes.content()
					else end
					one.show(content, format, ready or said)
				end
				return one
			end
			--: is_function(draw, { seens.Document, Optional(Ready) }, { Drawn })
			local function look() return around.seen("text", around.thing).document end
			--: is_function(look, {}, { seens.Document })
			-- Edit was begun in the formatted document, so that is shown again afterwards.
			local comes_back = before.comes_back == true
			local function show(as)
				--: is(as, String)
				local place, is_edit = drawn, as == "text" and not is_text
				chosen, is_text, is_large = as, as == "text", false
				if is_text and field then field:ask() else draw(look()).ask() end
				noted:wrote("as")
				around.keep()
				if place and is_edit then place.place(function(found) if is_text and field then field:show_place(found) end end) end
			end
			--: is_function(show, { String }, {})
			-- Editing is done in the text.
			local text_tool, tools = text.tools and text.tools[1], nil --: is(tools, Optional(List(way.Tool)))
			if text_tool then
				local tool = { id = text_tool.id, says = text_tool.says, stays = text_tool.stays, yields_escape = text_tool.yields_escape, begin = function()
					if not is_text then
						show("text")
						comes_back = true
					end
					text_tool.begin()
				end, finish = function()
					text_tool.finish()
					local goes_back = comes_back
					comes_back = false
					if goes_back then show("formatted") end
				end, give_up = text_tool.give_up } --: is(tool, way.Tool)
				tools = { tool }
			end
			-- As a person asks for it: that ends editing, and it stays so.
			local function choose(as)
				--: is(as, String)
				comes_back = false
				around.edited(false)
				show(as)
			end
			--: is_function(choose, { String }, {})
			local zoom = text.zoom
			local made = { page = function()
				noted:read("as")
				-- Also what is said about the file, such as that another program has changed it.
				local page = text.page()
				local document = look()
				if is_text then
					if is_large then
						local top = {} --: is(top, List(things.Thing))
						for i, one in ipairs(page.top) do top[i] = one end
						top[#top + 1] = { kind = "text", key = "large", look = page.look.trouble, text = "Large file: opened as text." }
						top[#top + 1] = { kind = "group", key = "large ways", look = page.look.both, children = { { kind = "button", key = "as_formatted", look = page.look.choice, text = around.label("as_formatted"), press = function() choose("formatted") end } } }
						return { title = page.title, look = page.look, top = top, main = page.main }
					end
					return page
				end
				if not is_current(document) and not is_due then
					is_due = true
					around.timers:after(0, function()
						is_due = false
						if not is_text then draw(look()) end
					end)
				end
				local top = {} --: is(top, List(things.Thing))
				for i, one in ipairs(page.top) do top[i] = one end
				for _, one in ipairs(asking(page.look)) do top[#top + 1] = one end
				return { title = page.title, look = document.sheet, top = top, main = { kind = "document", key = "document", document = "document", label = around.thing.name } }
			end, documents = function() return draw(look()).shown end, size = function()
				if is_text then return text.size() end
				local high = draw(look()).high(WIDE, MOST_HIGH)
				return WIDE, high and math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high))) or MOST_HIGH
			end, close = function(tell)
				local one = drawn
				if one then one.close() end
				text.close(tell)
			end, closing = text.closing, is_shared = text.is_shared, unsaved = text.unsaved, notes = function()
				noted:read("as")
				local notes = text.notes
				if not is_text or not notes then return nil, false end
				return notes()
			end, tools = tools, begins_editing = text.begins_editing, text = function()
				noted:read("as")
				return is_text and field or nil
			end, go_to_text = field and function()
				if not is_text then show("text") end
				return field
			end or nil, out = function()
				local out = text.out()
				if type(out) ~= "table" or out.is ~= "object" then return out end
				local all = {} --: is(all, Map(String, json.Json))
				for name, one in pairs(out.fields) do all[name] = one end
				all.as = chosen
				if comes_back then all.comes_back = true end
				return { is = "object", fields = all }
			end, actions = function()
				noted:read("as")
				local out, of_text = {}, {} --: is(out, List(invoking.Action)); is(of_text, Set(String))
				local function add(id, as)
					--: is(id, String); is(as, String)
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						choose(as)
						context.finish()
					end }
				end
				if not is_text and web and web.has_own(around.at()) then
					out[#out + 1] = { id = "web_ask_again", needs = {}, run = function(_, context)
						web.forget(around.at(), function(why)
							said(why)
							local one = drawn
							if one then one.load(false) end
						end)
						context.finish()
					end }
				end
				if is_text then add("as_formatted", "formatted") elseif field then
					add("as_text", "text")
					for _, one in ipairs(typing.actions(field)) do of_text[one.id] = true end
				end
				for _, one in ipairs(text.actions()) do
					local run = one.run
					if of_text[one.id] then continue end
					out[#out + 1] = not is_text and IN_TEXT[one.id] and { id = one.id, needs = one.needs, run = function(given, context)
						show("text")
						return run(given, context)
					end } or one
				end
				return out
			end, places = function()
				local out, one = {}, not is_text and drawn --: is(out, List(way.Place))
				if one then for i, heading in ipairs(one.headings()) do out[i] = { key = "heading " .. heading.id, label = heading.name, note = "Heading", go = function() one.go(heading.id) end } end end
				return out
			end, history = text.history, zoom = function(by)
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				noted:wrote("as")
				if zoom then zoom(by) end
			end, is_paper = true, looked = text.looked, reload = text.reload, shows_as = function() return is_text and "as_text" or "as_formatted" end, default_of = function(id)
				local value, setting_of = id == "as_formatted" and "formatted" or id == "as_text" and "text" or nil, around.view_setting
				local setting = setting_of and setting_of(format)
				if not value or not setting or not field then return nil end
				local usual = setting.value or field:size() > LARGE and "text" or "formatted"
				local out = { label = LABELS[format] or format, is_now = usual == value, set = function() setting.set(value) end } --: is(out, way.Default)
				return out
			end } --: is(made, way.View)
			if is_text then return told(made) end
			draw(look(), function(why)
				if why and field then around.say(why) end
				if not why or field then return told(made) end
				if drawn then drawn.close() end
				around.refuse(why)
				told(nil)
			end).ask()
		end
		--: is_function(wrap, { Optional(way.View), Optional(Packed) }, {})
		if not formatted.PACKED[format] then return o.text.open(around, function(view) wrap(view, nil) end) end
		if o.drawing.reads then
			local own = packed(around, nil)
			return wrap(own.view, own)
		end
		around.read(function(content)
			if content.is ~= "done" then return told(nil) end
			local own = packed(around, content.value)
			wrap(own.view, own)
		end)
	end
	local function small(begins, read, side, told, of)
		--: is(begins, String); is(read, Function({ results.Told(String) }, {})); is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		local format, glance, of_text = formatted.of(of.name), o.drawing.glance, o.text.small
		if not format or not of_text then return told(nil) end
		local function look(content, otherwise)
			--: is(content, String); is(otherwise, Function({}, {}))
			if not glance then return otherwise() end
			glance(content, format, function(found) if found then told(found) else otherwise() end end, of)
		end
		--: is_function(look, { String, Function({}, {}) }, {})
		local function look_at_all(otherwise)
			--: is(otherwise, Function({}, {}))
			read(function(content) if content.is == "done" then look(content.value, otherwise) else otherwise() end end)
		end
		--: is_function(look_at_all, { Function({}, {}) }, {})
		if formatted.PACKED[format] then
			if o.drawing.reads then return look("", function() told(nil) end) end
			return look_at_all(function() told(nil) end)
		end
		of_text(begins, read, side, function(found)
			if not found or not found.text or o.view_of(format) == "text" then return told(found) end
			look(begins, function()
				-- Such as a page with a long head.
				if o.drawing.reads or texts.size(begins) < way.BEGINS then return told(found) end
				look_at_all(function() told(found) end)
			end)
		end, of)
	end
	--: is_function(small, { String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {})
	local own = { id = "document", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { Options }, { way.Way })

return M
