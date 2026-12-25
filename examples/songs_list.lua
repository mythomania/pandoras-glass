-- The songs one below the other. Returns a look for examples/songs.lua: look(person, view) -> what makes the root element.
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local menus = require("ui.menu")
local parts_of = require("example.parts")
local song_view = require("example.song_view")

local floor = math.floor

local INK, PALE, SOFT, CARET, LINE = 0xff20242b, 0xff6b7280, 0xffb9d3ff, 0xffd0402b, 0xffc3c9d4
local ACCENT = 0xff2f6fde

-- args: color, corner radius, width of the border
local function plate(list, w, h, args)
	list:round_rect(0, 0, w, h, args[2] or 0, args[1] or 0, args[3] or 0, LINE)
end
--: is(plate, elements.Draw)

-- args: 1 if the button does nothing
local function button_plate(list, w, h, args, status)
	local off = args[1] == 1
	local color = off and 0xfff4f5f8 or status.pressed and 0xffd3d9e4 or status.hovered and 0xffeef1f6 or 0xffffffff
	local ring = status.focused and status.by_key
	list:round_rect(0, 0, w, h, 8, color, ring and 2 or 1, ring and ACCENT or LINE)
end
--: is(button_plate, elements.Draw)

-- Behind a song; args: 1 if it is chosen. The frame says where the keys go on from.
local function mark(list, w, h, args, status)
	if args[1] == 1 then list:fill(0, 0, w, h, 0xffdbe7ff) end
	if status.focused then list:round_rect(0, 0, w, h, 0, 0, 2, ACCENT) end
end
--: is(mark, elements.Draw)

local BAR, THUMB = 14, 28

-- args: what of the whole is seen, from and to
local function scroll_thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = bars.thumb(from, to, h, THUMB)
	list:round_rect(3, y, w - 6, size, 4, status.pressed and 0xff7d8694 or status.hovered and 0xff9aa2af or 0xffb9c0ca)
end
--: is(scroll_thumb, elements.Draw)

local function time(seconds)
	--: is(seconds, Number)
	return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

local PAGE, BOX, ROW = arrange.behind(16, 16), arrange.behind(10, 6), arrange.behind(12, 6)
local PARTS, SIDE, BESIDE = arrange.column(12, { 0, 0, 0, 1 }), arrange.row(12, { 1 }), arrange.row(0, { 1 })
local BUTTONS = arrange.row(12)

local function on(color, radius, border, margin, el)
	--: is(color, Number)
	--: is(radius, Number)
	--: is(border, Number)
	--: is(margin, elements.Arrange)
	--: is(el, elements.Element)
	return { kind = "group", arrange = margin, children = {
		{ kind = "drawing", draw = plate, args = { color, radius, border }, w = 0, h = 0 }, el } }
end
--: is_function(on, { Number, Number, Number, elements.Arrange, elements.Element }, { elements.Element })

return function(person, view)
	--: is(person, elements.Person)
	--: is(view, song_view.View)
	local part, songs, choice, parts = elements.part, view.songs, view.choice, parts_of.new(person)
	local body, small, large = person.style(16), person.style(13), person.style(22)

	local function title(id)
		local song = songs:get(id)
		if view.renames:has(id) then
			local field = view:title(id, body)
			return { kind = "text", key = "rename", text = field.editor.text, style = body, color = INK, editor = field.editor,
				stamp = field:shown(), selection = SOFT, caret = CARET, is = behaviors.edit({ name = "Title", field = field,
				done = function(how) view:close(id, how) end }) }
		end
		return { kind = "text", text = song and song.title or "", style = body, color = INK }
	end
	--: is_function(title, { String }, { elements.Element })

	-- For what is chosen; asked: the song where it was asked for.
	local asked = nil
	--: is(asked, Optional(String))
	local menu = menus.new({ name = "Songs", asking = view.kept:asking(), rtl = person.rtl, items = function()
		return {
			{ key = "rename", name = "Rename", disabled = choice.count ~= 1, run = function() view:open(view.list:chosen()) end },
			{ key = "delete", name = "Delete", run = function() songs:delete(view.list:chosen()) end },
		}
	end })

	local function song_row(id)
		local song, is = songs:get(id), view.list:option(id)
		is.context = function(p)
			-- As file managers do: beside what is chosen, it is about the one under the pointer.
			if not choice:has(id) then choice:only({ id }) end
			asked = id
			menu:show_at(p.x, p.y)
		end
		local children = {
			{ kind = "drawing", w = 0, h = 0, draw = mark, args = { choice:has(id) and 1 or 0 } },
			{ kind = "group", arrange = SIDE, children = {
				part("title", title, id),
				{ kind = "text", text = song and song.artist or "", style = small, color = PALE },
				{ kind = "text", text = time(song and song.seconds or 0), style = small, color = PALE },
			} },
		}
		--: is(children, List(elements.Element))
		if menu:opened() and asked == id then children[3] = parts:menu(menu) end
		return { kind = "group", arrange = ROW, is = is, children = children }
	end
	--: is_function(song_row, { String }, { elements.Element })

	local function search_field()
		local search = view:search(body)
		return on(0xffffffff, 8, 1, BOX, { kind = "text", key = "field", text = search.editor.text, style = body, color = INK,
			editor = search.editor, stamp = search:shown(), selection = SOFT, caret = CARET,
			is = behaviors.edit({ name = "Search", field = search }) })
	end
	--: is_function(search_field, { String }, { elements.Element })

	local function how_many()
		return { kind = "text", text = view.source.count() .. " songs", style = large, color = INK }
	end
	--: is_function(how_many, { String }, { elements.Element })

	local function button(name, words, press)
		--: is(name, String)
		--: is(words, Optional(String))
		--: is(press, Function({}, {}))
		return { kind = "group", key = "button", arrange = BOX, children = {
			{ kind = "drawing", w = 0, h = 0, draw = button_plate, args = { words and 0 or 1 } },
			{ kind = "text", text = words or name, style = small, color = words and INK or PALE },
		}, is = behaviors.button({ name = name, disabled = not words, press = press }) }
	end
	--: is_function(button, { String, Optional(String), Function({}, {}) }, { elements.Element })
	-- They say what they would do.
	local function undo_button()
		local back = songs:says()
		return button("Undo", back and "Undo " .. back, function() view:undo(false) end)
	end
	--: is_function(undo_button, { String }, { elements.Element })
	local function redo_button()
		local _, forth = songs:says()
		return button("Redo", forth and "Redo " .. forth, function() view:undo(true) end)
	end
	--: is_function(redo_button, { String }, { elements.Element })
	local function form_button() return button("Tiles", "Tiles", function() view:show_as("tiles") end) end
	--: is_function(form_button, { String }, { elements.Element })
	local function again_button() return button("New window", "New window", view.again) end
	--: is_function(again_button, { String }, { elements.Element })

	local function songs_list()
		-- What was found is another list, with a place of its own; the whole one is where it was when one comes back.
		local text = view.shown:looks_for()
		return { kind = "view", key = text == "" and "songs" or "found " .. text, source = view.source, item = song_row,
			fill = arrange.lines, bar = view.bar, is = view.list:is() }
	end
	--: is_function(songs_list, { String }, { elements.Element })

	local function scroll_bar()
		local bar = view.bar
		local from, to = bar:shows()
		return { kind = "drawing", draw = scroll_thumb, args = { from, to }, w = BAR, h = 0,
			is = behaviors.scroll_bar({ name = "Songs", bar = bar, least = THUMB, track = function(at)
				bar:go(at)
				return true
			end }) }
	end
	--: is_function(scroll_bar, { String }, { elements.Element })

	local function root()
		return on(0xfff4f5f8, 0, 0, PAGE, { kind = "group", arrange = PARTS,
			is = { role = "group", name = "Songs", key = function(e) return view:key(e) end },
			children = {
				part("how many", how_many),
				part("search", search_field),
				{ kind = "group", arrange = BUTTONS, children = { part("undo", undo_button), part("redo", redo_button),
					part("form", form_button), part("again", again_button) } },
				{ kind = "group", arrange = BESIDE, children = { part("list", songs_list), part("bar", scroll_bar) } },
			} })
	end
	--: is_function(root, { String }, { elements.Element })
	return root
end
