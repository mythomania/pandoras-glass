-- What a program is handed of its own store (docs/store.md, section 8): what is in it, and nothing that leads to a file or to another
-- program's. It knows when something has to wait, or couldn't be stored, so that a view can tell the person.
--
--   own.new({ keeper, name, now_ms(), wake(f, time), log(message), ui }) -> own. keeper: things.store's. name: whose words the
--     program's are. wake: linux.sockets'. ui: ui.kept's plain data as text and back, by its four parts; whoever can hand
--     things.plain's on does, as here nothing says that what it read is such data
--   own.person, own.program: the store, for what the person does and for what the program says by itself
--   own:change(target, says, f, ended, who): target: one of those two, a thing, or an undo of its own. f(refuse, tell): refuse(why) ends it, and nothing
--     is changed. tell(done): how far it is, from 0 to 1, if it may take long. ended(why): called once, now or later. why: nil if all that f wrote is stored, else for the person to read, why nothing is.
--     who: whose it is, for own:says(), or nil
--   own:step(doing, forth, ended, who): the same with a step of an undo. ended(why, back): back: what was changed and what was left, or nil
--   own:put(thing, fields, of): what the program keeps for itself in a thing that is on the thing `of`, if that is given. What is the same
--     already isn't written. If it can't be stored it's tried again until it can be
--   own:forget(thing): what was put there
--   own:put_ui(thing, saved, fields, of): the same with what ui.kept gives; own:ui(thing) -> that, or nil
--   own:is_kept(thing) -> whether something was put there, and not forgotten
--   own:is_waiting() -> whether a change waits or is under way, whose end will be told
--   own:says() -> what the person has to know about storing right now, or nil; if a large change is under way for a while, how far it is, and whose it is
--   own:close(): no more is stored from here on, except what waits already
local changes = require("things.changes")
local keeping = require("ui.kept")
local things = require("things.store")

local M = {}

-- How long after something was stored the disk is waited for, how long something waits until that is said, how long a large change is under way until
-- that is said, and when what couldn't be stored is tried again (ms).
local SETTLED_AFTER, SAID_AFTER, LARGE_AFTER, AGAIN_AFTER = 1000, 1000, 300, 5000

-- write: that part of it. read: all, from what write gave for each part; nil if there is something else in it
--: Texts = { write = Function({ keeping.Saved, String }, { String }), read = Function({ Map(String, String) }, { Optional(keeping.Saved) }) }
--: Target = { change = Function({ List(things.Word), Function({}, {}), Optional(things.Ended) }, { Boolean }) }
--: Refuse = Function({ String }, {})
--: Tell = Function({ Number }, {})
-- since: when it was begun. done: how far it says it is
--: Progress = { is_going = Boolean, done = Number }
--: Waits = { since = Number, done = Optional(Number), who = Optional(String) }
--: Ended = Function({ Optional(String) }, {})
--: Fields = Map(String, things.Plain)
--: Put = { thing = things.Thing, fields = Fields, of = Optional(things.Thing) }
--: Options = { keeper = things.Keeper, name = String, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:     log = Function({ String }, {}), ui = Texts }

-- What ui.kept gives has these parts. Each is a field, so that only what is different is written.
local PARTS = { "choices", "places", "fields", "focus", "planes" }
--: is(PARTS, List(String))

--: extends(things.Store, Target)
--: extends(things.Thing, Target)
--: extends(things.Doing, Target)

local Own = {}
Own.__index = Own

function M.new(o)
	--: is(o, Options)
	local keeper, since, failed = o.keeper, {}, {}
	--: is(since, List(Waits))
	--: is(failed, Map(String, Put))
	-- since: the changes that wait, or are under way. failed: what couldn't be put, by the thing
	local one = setmetatable({ person = keeper.person, program = keeper.for_program({ program = o.name, version = "1" }), now_ms = o.now_ms, wake = o.wake, log = o.log,
		texts = o.ui, since = since, failed = failed, is_late = false, is_closed = false, is_settling = false, changes = changes.new(),
		settle = function() end, look = function() end, again = function() end, progress = nil, look_how_far = function() return nil end }, Own)
	--: is(one.settle, Function({}, {})); is(one.look, Function({}, {})); is(one.again, Function({}, {}))
	--: is(one.progress, Optional(Progress)); is(one.look_how_far, Function({}, { Optional(Progress) }))
	one.settle = function()
		one.is_settling = false
		keeper.settle(function() end)
	end
	one.look = function()
		local first = one.since[1]
		if one.is_late or not first then return end
		local _, wrote = keeper.waiting()
		local passed = one.now_ms() - first.since
		if passed < LARGE_AFTER then return one.wake(one.look, first.since + LARGE_AFTER) end
		if not wrote and passed < SAID_AFTER then return one.wake(one.look, first.since + SAID_AFTER) end
		one.is_late = true
		one.changes:wrote("says")
	end
	one.again = function()
		for _, put in pairs(one.failed) do one:put(put.thing, put.fields, put.of) end
	end
	local reader = changes.reader(function()
		one.progress = nil
		one.changes:wrote("says")
	end)
	-- As it was when that was told last, so that whoever asks twice in between hears the same.
	one.look_how_far = function()
		local progress = changes.reading(reader, function()
			local first, _, wrote, of = one.since[1], keeper.waiting()
			local done = first and first.done or wrote and of and of > 0 and wrote / of or 0
			local now = { is_going = wrote ~= nil, done = math.floor(math.min(done, 1) * 100) / 100 }
			--: is(now, Progress)
			return now
		end)
		--: is(progress, Optional(Progress))
		one.progress = progress
		return progress
	end
	return one
end

local function stored(self)
	--: is(self, Own)
	if self.is_settling then return end
	self.is_settling = true
	self.wake(self.settle, self.now_ms() + SETTLED_AFTER)
end

local function couldnt(self, why)
	--: is(self, Own)
	--: is(why, String)
	self.log("something couldn't be stored: " .. why)
	return "This couldn't be stored: " .. why
end

-- begin(told) -> whether it's done. If not, told is called when it is, or has failed.
local function run(self, waits, begin, ended)
	--: is(self, Own)
	--: is(waits, Waits)
	--: is(begin, Function({ Ended }, { Boolean }))
	--: is(ended, Ended)
	local how, why = attempt(function()
		return begin(function(why)
			table.remove(self.since, 1)
			if not self.since[1] and self.is_late then
				self.is_late = false
				self.changes:wrote("says")
			end
			if not why then stored(self) end
			ended(why)
		end) and "done" or "waits"
	end)
	if how == "waits" then
		self.since[#self.since + 1] = waits
		self.look()
		return
	end
	if how then stored(self) end
	ended(not how and (why or "") or nil)
end

local function waits_of(self, who)
	--: is(self, Own)
	--: is(who, Optional(String))
	return { since = self.now_ms(), done = nil, who = who }
end
--: is_function(waits_of, { Own, Optional(String) }, { Waits })

function Own:change(target, says, f, ended, who)
	--: is(target, Target)
	--: is(says, List(things.Word))
	--: is(f, Function({ Refuse, Tell }, {}))
	--: is(ended, Ended)
	--: is(who, Optional(String))
	local refused, waits = nil, waits_of(self, who)
	--: is(refused, Optional(String))
	run(self, waits, function(told)
		return target.change(says, function()
			f(function(why)
				refused = why
				error(why, 0)
			end, function(done) waits.done = done end)
		end, told)
	end, function(why) ended(why and (refused or couldnt(self, why)) or nil) end)
end

function Own:step(doing, forth, ended, who)
	--: is(doing, things.Doing)
	--: is(forth, Boolean)
	--: is(ended, Function({ Optional(String), Optional(things.Back) }, {}))
	--: is(who, Optional(String))
	local back = nil
	--: is(back, Optional(things.Back))
	run(self, waits_of(self, who), function(told)
		local now = doing.step(forth, function(why, later)
			back = later
			told(why)
		end)
		if now then back = now end
		return now ~= nil
	end, function(why) ended(why and couldnt(self, why) or nil, back) end)
end

local function is_there(put)
	--: is(put, Put)
	local thing, of = put.thing, put.of
	for name, value in pairs(put.fields) do
		local now = nil
		--: is(now, Optional(things.Plain))
		if type(value) == "string" then now = thing.text(name) elseif type(value) == "number" then now = thing.number(name) else now = thing.flag(name) end
		if now ~= value then return false end
	end
	local on = of and thing.link("of")
	return not of or on ~= nil and on.id == of.id
end
--: is_function(is_there, { Put }, { Boolean })

function Own:put(thing, fields, of)
	--: is(thing, things.Thing)
	--: is(fields, Fields)
	--: is(of, Optional(things.Thing))
	if self.is_closed then return end
	local put = { thing = thing, fields = fields, of = of }
	--: is(put, Put)
	local function become(failed)
		--: is(failed, Optional(Put))
		local before = next(self.failed) ~= nil
		self.failed[thing.id] = failed
		if (next(self.failed) ~= nil) ~= before then self.changes:wrote("says") end
		if failed then self.wake(self.again, self.now_ms() + AGAIN_AFTER) end
	end
	-- Something that waits may still write to it.
	if not self:is_waiting() and is_there(put) then return become(nil) end
	self:change(self.program, {}, function()
		for name, value in pairs(fields) do thing.set(name, value) end
		if of then thing.set_link("of", of) end
	end, function(why) become(why and put or nil) end)
end
--: is_function(Own.put, { Own, things.Thing, Fields, Optional(things.Thing) }, {})

function Own:is_kept(thing)
	--: is(thing, things.Thing)
	return thing.flag("gone") == false
end
--: is_function(Own.is_kept, { Own, things.Thing }, { Boolean })

function Own:forget(thing)
	--: is(thing, things.Thing)
	self:put(thing, { gone = true }, nil)
end

function Own:put_ui(thing, saved, fields, of)
	--: is(thing, things.Thing)
	--: is(saved, keeping.Saved)
	--: is(fields, Fields)
	--: is(of, Optional(things.Thing))
	local all = { gone = false }
	--: is(all, Fields)
	for _, part in ipairs(PARTS) do all[part] = self.texts.write(saved, part) end
	for name, value in pairs(fields) do all[name] = value end
	self:put(thing, all, of)
end
--: is_function(Own.put_ui, { Own, things.Thing, keeping.Saved, Fields, Optional(things.Thing) }, {})

function Own:ui(thing)
	--: is(thing, things.Thing)
	if not self:is_kept(thing) then return nil end
	local parts = {}
	--: is(parts, Map(String, String))
	for _, part in ipairs(PARTS) do parts[part] = thing.text(part) end
	local saved = self.texts.read(parts)
	if not saved then self.log("where somebody was can't be read, so that begins anew") end
	return saved
end
--: is_function(Own.ui, { Own, things.Thing }, { Optional(keeping.Saved) })

function Own:is_waiting() return self.since[1] ~= nil end

function Own:says()
	self.changes:read("says")
	local first = self.since[1]
	if self.is_late and first then
		local progress = self.progress or self.look_how_far()
		if not progress or not progress.is_going then return "Something else is storing. This will be done after it." end
		return "Something large is being stored. What is done now comes after it.", progress.done, first.who
	end
	return next(self.failed) ~= nil and "Where you are and what is half typed can't be stored right now." or nil
end
--: is_function(Own.says, { Own }, { Optional(String), Optional(Number), Optional(String) })

function Own:close()
	self.is_closed = true
	for _, f in ipairs({ self.settle, self.look, self.again }) do self.wake(f, nil) end
end

M.Own = Own

return M
