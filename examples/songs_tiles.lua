-- The songs as tiles, white on black. Returns a look for examples/songs.lua, like examples/songs_list.lua, of which it
-- knows nothing.
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local fields = require("ui.field")
local song_view = require("example.song_view")

local WHITE, GRAY, DARK = 0xffffffff, 0xff9a9a9a, 0xff303030
local BAR, THUMB = 20, 40

-- args: color
local function fill(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0) end
--: is(fill, elements.Draw)

-- args: 1 if it is chosen
local function tile_plate(list, w, h, args, status)
	list:fill(2, 2, w - 4, h - 4, args[1] == 1 and 0xff704a00 or DARK)
	if status.focused then list:stroke({ 2, 2, w - 2, 2, w - 2, h - 2, 2, h - 2, 2, 2 }, 2, WHITE) end
end
--: is(tile_plate, elements.Draw)

local function underline(list, w, h, _, status)
	if status.focused or status.hovered then list:fill(0, h - 2, w, 2, status.focused and WHITE or GRAY) end
end
--: is(underline, elements.Draw)

-- args: from and to
local function thumb(list, w, h, args)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = bars.thumb(from, to, h, THUMB)
	list:fill(4, y, w - 4, size, GRAY)
end
--: is(thumb, elements.Draw)

local PAGE, INSIDE = arrange.behind(0, 0), arrange.behind(8, 8)
local PARTS, TOP, BESIDE, TILE = arrange.column(8, { 0, 1 }), arrange.row(24, { 1 }), arrange.row(0, { 1 }), arrange.column(2)

return function(person, view)
	--: is(person, elements.Person)
	--: is(view, song_view.View)
	local part, songs = elements.part, view.songs
	local style = person.style(14)
	local tiles = arrange.tiles(style.size * 13, style.size * 5)

	local function field(key, name, on, done)
		--: is(key, String)
		--: is(name, String)
		--: is(on, fields.Field)
		--: is(done, Optional(Function({ String }, {})))
		return { kind = "text", key = key, text = on.editor.text, style = style, color = WHITE, editor = on.editor,
			stamp = on:shown(), selection = 0xff4060a0, caret = WHITE, is = behaviors.edit({ name = name, field = on, done = done }) }
	end
	--: is_function(field, { String, String, fields.Field, Optional(Function({ String }, {})) }, { elements.Element })

	local function title(id)
		local song = songs:get(id)
		if view.renames:has(id) then
			return field("rename", "Title", view:title(id, style), function(how) view:close(id, how) end)
		end
		return { kind = "text", text = song and song.title or "", style = style, color = WHITE }
	end
	--: is_function(title, { String }, { elements.Element })

	local function tile(id)
		local song = songs:get(id)
		return { kind = "group", arrange = INSIDE, is = view.list:option(id), children = {
			{ kind = "drawing", w = 0, h = 0, draw = tile_plate, args = { view.choice:has(id) and 1 or 0 } },
			{ kind = "group", arrange = TILE, children = { part("title", title, id),
				{ kind = "text", text = song and song.artist or "", style = style, color = GRAY } } },
		} }
	end
	--: is_function(tile, { String }, { elements.Element })

	local function search()
		return { kind = "group", arrange = INSIDE, children = { { kind = "drawing", w = 0, h = 0, draw = fill, args = { DARK } },
			field("field", "Search", view:search(style), nil) } }
	end
	--: is_function(search, { String }, { elements.Element })

	local function word(name, press)
		--: is(name, String)
		--: is(press, Function({}, {}))
		return { kind = "group", key = name, arrange = INSIDE, is = behaviors.button({ name = name, press = press }), children = {
			{ kind = "drawing", w = 0, h = 0, draw = underline, args = {} },
			{ kind = "text", text = name, style = style, color = WHITE },
		} }
	end
	--: is_function(word, { String, Function({}, {}) }, { elements.Element })
	local words = { word("List", function() view:show_as("list") end), word("New window", view.again) }
	--: is(words, List(elements.Element))

	local function songs_view()
		local text = view.shown:looks_for()
		return { kind = "view", key = text == "" and "songs" or "found " .. text, source = view.source, item = tile, fill = tiles,
			bar = view.bar, is = view.list:is() }
	end
	--: is_function(songs_view, { String }, { elements.Element })

	local function scroll_bar()
		local bar = view.bar
		local from, to = bar:shows()
		return { kind = "drawing", draw = thumb, args = { from, to }, w = BAR, h = 0, is = behaviors.scroll_bar({ name = "Songs",
			bar = bar, least = THUMB, track = function(at)
				bar:go(at)
				return true
			end }) }
	end
	--: is_function(scroll_bar, { String }, { elements.Element })

	local function root()
		return { kind = "group", arrange = PAGE, is = { role = "group", name = "Songs",
			key = function(e) return view:key(e) end }, children = {
			{ kind = "drawing", w = 0, h = 0, draw = fill, args = { 0xff000000 } },
			{ kind = "group", arrange = PARTS, children = {
				{ kind = "group", arrange = TOP, children = { part("search", search), words[1], words[2] } },
				{ kind = "group", arrange = BESIDE, children = { part("list", songs_view), part("bar", scroll_bar) } },
			} },
		} }
	end
	--: is_function(root, { String }, { elements.Element })
	return root
end
