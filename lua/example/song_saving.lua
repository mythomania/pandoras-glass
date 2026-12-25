-- When the songs are kept, and what: what was done to them, what each device did and has open, and what the line has to know so as
-- not to do anything twice. All of it at once, as the parts belong together.
--
--   song_saving.new({ program, handing, keep(out), now_ms(), later(ms) }) -> saving. program: of examples/songs.lua. handing: web.server's.
--     later: turn has to be called after so long, or earlier
--   saving:save(): now
--   saving:turn() -> after how many ms it has to be called again, or nil: saves what was done more than AFTER ago
local changes = require("things.changes")
local devices_of = require("web.devices")
local handings = require("example.song_handing")
local servers = require("web.server")
local songs_of = require("example.songs")

local M = {}

-- What is done is kept so long after (ms). Whoever pulls the plug loses no more than that.
local AFTER = 1000
M.AFTER = AFTER

--: Out = { handing = Optional(servers.Saved) }
--: Program = { place = String, songs = songs_of.Songs, handing = handings.Handing, out = Function({}, { Out }) }
--: Handing = { devices = devices_of.Devices, out = Method({}, { servers.Saved }) }
--: Options = { program = Program, handing = Handing, keep = Function({ Out }, {}), now_ms = Function({}, { Number }), later = Function({ Number }, {}) }

local Saving = {}
Saving.__index = Saving

function M.new(o)
	--: is(o, Options)
	local changed = function() end
	--: is(changed, Function({}, {}))
	local one = setmetatable({ program = o.program, handing = o.handing, keep = o.keep, now_ms = o.now_ms, due = nil,
		noted = changes.reader(function() changed() end) }, Saving)
	--: is(one.due, Optional(Number))
	changed = function()
		one.due = one.now_ms() + AFTER
		o.later(AFTER)
	end
	return one
end

function Saving:save()
	local program, handing = self.program, self.handing
	self.due = nil
	-- Only who is still let in has something that is kept.
	local there = {}
	--: is(there, Map(String, Boolean))
	for _, device in ipairs(handing.devices:list()) do there[device.id] = true end
	for _, place in ipairs(program.handing:places()) do
		if place ~= program.place and not there[place] then program.handing:let_out(place) end
	end
	local out = program.out()
	out.handing = handing:out()
	self.keep(out)
	changes.reading(self.noted, function()
		for _, of in ipairs({ program.songs.changes, program.handing.changes, handing.devices.changes }) do of:read("*") end
		return true
	end)
end

function Saving:turn()
	local due = self.due
	if not due then return nil end
	local left = due - self.now_ms()
	if left > 0 then return left end
	self:save()
	return nil
end
--: is_function(Saving.turn, { Saving }, { Optional(Number) })

M.Saving = Saving

return M
