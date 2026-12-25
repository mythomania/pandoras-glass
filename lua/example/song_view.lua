-- One way into the songs, for the examples: what is searched, chosen and being renamed in one window, and what the keys do.
-- It knows no looks. Two looks of the same view meet only here and in the names that they give their elements: "search"
-- for the field, "list" for what is around the view of the songs.
--
--   song_view.new(options) -> view
--   view:search(), view:title(id) -> field; title: of a song that is being renamed. They can be given a style, for looks that
--     don't give the field one themselves (field:wear).
--   view:close(id, how): the renaming is over, as ui.behaviors' edit says
--   view:undo(redo): the songs that changed are chosen afterwards and in sight, even if a search had left them out
--   view:key(e): Ctrl+Z and Ctrl+Y, for the outermost element
--   view:form() -> "list" or "tiles"; view:show_as(form): the same view, in another form
local bars = require("ui.bar")
local changes = require("things.changes")
local choices = require("ui.choice")
local elements = require("ui.elements")
local fields = require("ui.field")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local lists = require("ui.list")
local songs_of = require("example.songs")
local sorted = require("things.sorted")

local M = {}

-- style: for fields until a look gives them its own. kept: of this window alone. again(): opens another window. form: how it is shown at first.
--: Options = { songs = songs_of.Songs, style = layouts.Wanted, kept = keeping.Kept, now_ms = Function({}, { Number }), form = String, again = Function({}, {}) }

local View = {}
View.__index = View

function M.new(o)
	--: is(o, Options)
	local songs = o.songs
	local shown = sorted.new(songs.changes, function() return songs:ids() end, function(id)
		local song = songs:get(id)
		return song and song.title
	end)
	local source = {
		count = function() return shown:count() end,
		key_at = function(i) return shown:key_at(i) end,
		index_of = function(id) return shown:index_of(id) end,
		name = function(id)
			local song = songs:get(id)
			return song and song.title .. ", " .. song.artist or ""
		end,
	}
	--: is(source, elements.Source)
	local choice = o.kept:choice("songs")
	-- Set below, as the list is part of the view that its keys act on.
	local open, key = nil, nil
	--: is(open, Optional(Function({ List(String) }, {})))
	--: is(key, Optional(Function({ elements.Key }, { Boolean })))
	local list = lists.new({ name = "Songs", source = source, asked = o.kept:asking():of(source), choice = choice,
		open = function(ids) if open then open(ids) end end, key = function(e) return key ~= nil and key(e) end })
	local view = setmetatable({ songs = songs, kept = o.kept, shown = shown, source = source, choice = choice,
		renames = o.kept:choice("renames"), list = list, bar = bars.new(), style = o.style, again = o.again, now_ms = o.now_ms, as = o.form,
		changes = changes.new() }, View)
	open = function(ids) view:open(ids) end
	key = function(e)
		if e.key == "f2" then view:open(list:chosen())
		elseif e.key == "delete" then songs:delete(list:chosen())
		else return false end
		return true
	end
	shown:find(view:search(o.style).editor.text)
	return view
end

function View:search(style)
	--: is(style, Optional(layouts.Wanted))
	local shown = self.shown
	local options = { style = style or self.style, now_ms = self.now_ms, changed = function(text) shown:find(text) end }
	--: is(options, fields.Options)
	return self.kept:field("search", options)
end

function View:title(id, style)
	--: is(id, String)
	--: is(style, Optional(layouts.Wanted))
	local song = self.songs:get(id)
	local options = { style = style or self.style, now_ms = self.now_ms, text = song and song.title or "" }
	--: is(options, fields.Options)
	return self.kept:field("rename/" .. id, options)
end

-- Only one at a time.
function View:open(ids)
	--: is(ids, List(String))
	local id = ids[1]
	if not id or #ids > 1 or self.renames.keys[id] or not self.songs:get(id) then return end
	local field = self:title(id, self.style)
	field.editor:select_all()
	field:ask()
	self.renames:set(id, true)
	self.choice:activate(id)
end

function View:close(id, how)
	--: is(id, String)
	--: is(how, String)
	local text = self:title(id, self.style).editor.text
	self.renames:set(id, false)
	self.kept:forget("rename/" .. id)
	if how ~= "escape" and text:find("%S") then self.songs:rename(id, text) end
end

function View:undo(redo)
	--: is(redo, Boolean)
	local ids = self.songs:undo(redo)
	local first, search = ids[1], self:search(self.style)
	if not first then return end
	local _, there = self.shown:index_of(first)
	if not there and self.songs:get(first) then
		search.editor:set_text("")
		search:touched()
	end
	self.choice:only(ids)
end

function View:key(e)
	--: is(e, elements.Key)
	if not e.ctrl or e.alt or e.super or e.key ~= "z" and e.key ~= "y" then return false end
	self:undo(e.shift or e.key == "y")
	return true
end

function View:form()
	self.changes:read("")
	return self.as
end

function View:show_as(form)
	--: is(form, String)
	self.as = form
	self.changes:wrote("")
end

M.View = View

return M
