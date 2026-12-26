-- The things, in the store: the only file here that knows how what is shown is kept, and that anything is.
--
--   holding(options) -> holding; options: keeper: things.store's; tell: loose.telling's; unix_time(); log(message)
--   holding:bring(came, done): makes things of what came (loose.taking), each with a view, as one step. done(ids)
--   holding:item(id) -> Item, or nil if it's gone; holding:find(words) -> a source of ids, the newest first
--   holding:views() -> a list of { id, item }: what is to be shown at the moment, as ids
--   holding:show(id): one more view of it; holding:put_away(view): only the view is gone
--   holding:delete(ids), holding:set(id, field, value, says): as a person does them, so they can be taken back
--   holding:undoing(id) -> { says() -> back, forth, step(forth) }: of what was done to that thing; without an id, of all of it
--   holding:tool(field, value, title): there is this one, unless somebody has deleted it
--   holding:is_coming(): something is still being read
-- What is said about a thing is its fields, and none has to be there: kind "item", shows, title, text or content, type, width, height, length, crop
-- (things.places), when_done, sets and to (of a tool), added. A view is a thing of its own that is on what it shows, so it goes and comes back with that.
-- Nothing says where it is on the screen: that's up to the compositor.
local controls = require("ui.control")
local pictures = require("picture.picture")
local property = require("finding.property")
local places = require("things.places")
local stores = require("things.store")
local taking = require("loose.taking")
local telling = require("loose.telling")

--: Options = { keeper = stores.Keeper, tell = Function({ Function({ telling.Told }, {}), Optional(String) }, {}), unix_time = Function({}, { Number }), log = Function({ String }, {}) }
-- width, height: 1 if nobody knows. path: of its bytes, which nobody may write to; nil if it's a text or has none. sets, to: of a tool.
--: Item = { id = String, shows = String, title = Optional(String), text = Optional(String), type = Optional(String), path = Optional(String), size = Number, width = Number, height = Number, length = Optional(Number), crop = Optional(pictures.Part), when_done = Optional(String), sets = Optional(String), to = Optional(String) }
--: View = { id = String, item = String }
--: Undoing = { says = Function({}, { Optional(String), Optional(String) }), step = Function({ Boolean }, {}) }

--: extends(places.Area, pictures.Part)

local M = {}

local Holding = {}
Holding.__index = Holding

-- Of all undos in the store, the one for what a person does here by hand.
local HAND = "hand"
local AUTHOR = { program = "loose", version = "1" }
--: is(AUTHOR, stores.Author)
-- What a person reads of what was done.
local NAMES = { picture = "a picture", film = "a film", sound = "a sound", text = "a text", file = "a file", tool = "a tool" }
--: is(NAMES, Map(String, String))

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, person = o.keeper.person, own = o.keeper.for_program(AUTHOR, nil), coming = 0 }, Holding)
end

function Holding:item(id)
	--: is(id, String)
	local thing = self.person.thing(id)
	if not thing or thing.is_gone() or thing.text("kind") ~= "item" then return nil end
	local content, crop, shows, mime = thing.content("content"), thing.text("crop"), thing.text("shows") or "file", thing.text("type")
	-- Earlier versions took a song for the picture of its cover, and kept that.
	if shows == "picture" and mime and mime:find("^audio/") then shows = "sound" end
	local place = crop and places.read(crop)
	return { id = id, shows = shows, title = thing.text("title"), text = thing.text("text"), type = mime, path = content and self.o.keeper.path_of(content),
		size = content and content.size or 0, width = thing.number("width") or 1, height = thing.number("height") or 1, length = thing.number("length"),
		crop = place and place.area, when_done = thing.text("when_done"), sets = thing.text("sets"), to = thing.text("to") }
end
--: is_function(Holding.item, { Holding, String }, { Optional(Item) })

function Holding:is_coming() return self.coming > 0 or self.o.keeper.taking() > 0 end

--: Made = { told = telling.Told, content = Optional(stores.Content), title = Optional(String) }

function Holding:bring(came, done)
	--: is(came, List(taking.Came))
	--: is(done, Function({ List(String), Optional(String) }, {}))
	local made, left, why = {}, #came, nil
	--: is(made, Map(Number, Made))
	--: is(why, Optional(String))
	self.coming = self.coming + 1
	local store = self.person
	local function finish()
		local ids = {}
		--: is(ids, List(String))
		local first = nil
		--: is(first, Optional(String))
		for i = 1, #came do if made[i] then first = first and "several things" or NAMES[made[i].told.shows] or "a thing" end end
		local function write()
			for i = 1, #came do
				local one = made[i]
				if one then
					local thing, view, told = store.new(), store.new(), one.told
					ids[#ids + 1] = thing.id
					thing.set("kind", "item")
					thing.set("shows", told.shows)
					thing.set("added", self.o.unix_time())
					thing.set("title", one.title or told.title)
					thing.set("type", told.type)
					thing.set("text", told.text)
					if not told.text then thing.set_content("content", one.content) end
					thing.set("width", told.width)
					thing.set("height", told.height)
					thing.set("length", told.length)
					view.set("kind", "view")
					view.set_link("of", thing)
				end
			end
		end
		if first then store.doing(HAND).change({ "adding " .. first }, write) end
		self.coming = self.coming - 1
		done(ids, why)
	end
	local function one_less()
		left = left - 1
		if left == 0 then finish() end
	end
	if left == 0 then return finish() end
	for i, one in ipairs(came) do
		local path, bytes, text = one.path, one.bytes, one.text
		local name = (path or one.name or ""):match("[^/]+$")
		if text then
			made[i] = { told = { shows = "text", type = "text/plain", text = (text:gsub("\r\n?", "\n"):gsub("%z", "")) }, title = nil }
			one_less()
		else
			local function kept(content, problem)
				--: is(content, Optional(stores.Content))
				--: is(problem, Optional(String))
				if not content then
					why = (name or "it") .. " couldn't be kept: " .. (problem or "")
					self.o.log(why)
					return one_less()
				end
				self.o.tell(function(told)
					told.type = told.type or one.type
					made[i] = { told = told, content = content, title = name }
					one_less()
				end, self.o.keeper.path_of(content))
			end
			if path then self.o.keeper.take_in(path, kept) else
				local coming, problem = store.receive()
				local ok = false
				if coming then
					local wrote, trouble = coming.write(bytes or "")
					ok, problem = wrote == true, trouble
					if ok then coming.finish(kept) else coming.drop() end
				end
				if not ok then kept(nil, problem) end
			end
		end
	end
end

-- By the time that they were added, but the last one first.
function Holding:find(words)
	--: is(words, String)
	local asked = { kind = "item", order = "added", conditions = property.typed(words) }
	--: is(asked, stores.Query)
	local all = self.person.find(asked)
	return { count = all.count, key_at = function(i) return all.key_at(all.count() - i + 1) end, index_of = function(key)
		local index, is_there = all.index_of(key)
		return index and all.count() - index + 1, is_there
	end, name = function(key)
		local item = self:item(key)
		return item and (item.title or item.text or NAMES[item.shows]) or ""
	end }
end
--: is_function(Holding.find, { Holding, String }, { controls.Source })

function Holding:views()
	local asked, out = { kind = "view" }, {}
	--: is(asked, stores.Query)
	--: is(out, List(View))
	local all = self.own.find(asked)
	for i = 1, all.count() do
		local id = all.key_at(i)
		local view = id and self.own.thing(id)
		local item = view and view.link("of")
		if id and item and not item.is_gone() then out[#out + 1] = { id = id, item = item.id } end
	end
	return out
end

function Holding:show(id)
	--: is(id, String)
	local own = self.own
	own.change({ "show" }, function()
		local view, item = own.new(), own.thing(id)
		view.set("kind", "view")
		view.set_link("of", item)
	end)
end

function Holding:put_away(id)
	--: is(id, String)
	local own = self.own
	own.change({ "put away" }, function()
		local view = own.thing(id)
		if view and not view.is_gone() then view.delete() end
	end)
end

function Holding:delete(ids)
	--: is(ids, List(String))
	local store, first = self.person, ids[1]
	local item = first and self:item(first)
	if not first or not item then return end
	local thing = store.thing(first)
	local doing = #ids == 1 and thing and thing.doing(HAND) or store.doing(HAND)
	doing.change({ "deleting " .. (#ids == 1 and NAMES[item.shows] or ("%d things"):format(#ids)) }, function()
		for _, id in ipairs(ids) do
			local one = store.thing(id)
			if one and not one.is_gone() then one.delete() end
		end
	end)
end

function Holding:set(id, field, value, says)
	--: is(id, String)
	--: is(field, String)
	--: is(value, Optional(String))
	--: is(says, String)
	local thing = self.person.thing(id)
	if thing and not thing.is_gone() then
		thing.doing(HAND).change({ says }, function() thing.set(field, value) end)
	end
end

function Holding:crop(id, part)
	--: is(id, String)
	--: is(part, Optional(pictures.Part))
	self:set(id, "crop", part and places.area("content", { x = part.x, y = part.y, width = part.width, height = part.height }) or nil, part and "cropping" or "showing all of it")
end

-- A text has an undo of its own while it's written in, so there is no other for the same letters. What it was is in the history.
function Holding:write(id, text)
	--: is(id, String)
	--: is(text, String)
	local thing = self.person.thing(id)
	if thing and not thing.is_gone() then thing.change({ "writing" }, function() thing.set("text", text) end) end
end

function Holding:undoing(id)
	--: is(id, Optional(String))
	local thing = id and self.person.thing(id)
	local function logged(why)
		--: is(why, Optional(String))
		if why then self.o.log(why) end
	end
	if id and not thing then return { says = function() return nil, nil end, step = function() end } end
	local doing = thing and thing.doing(HAND) or self.person.doings(HAND)
	return { says = doing.says, step = function(forth) doing.step(forth, logged) end }
end
--: is_function(Holding.undoing, { Holding, Optional(String) }, { Undoing })

function Holding:tool(field, value, title)
	--: is(field, String)
	--: is(value, String)
	--: is(title, String)
	local tool = self.own.named(field .. " " .. value)
	if tool.is_gone() or tool.text("kind") then return end
	self.own.change({ "a tool" }, function()
		tool.set("kind", "item")
		tool.set("shows", "tool")
		tool.set("title", title)
		tool.set("sets", field)
		tool.set("to", value)
		tool.set("added", self.o.unix_time())
	end)
end

M.Holding = Holding

return M
