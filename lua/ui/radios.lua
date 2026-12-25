-- One out of a few that are all seen: ARIA's radio group, with the keys of its Authoring Practices. Tab goes to the one that is
-- chosen, arrows to the next one, which is chosen by that. What it looks like isn't its business.
--
--   radios.new() -> radios; make one for each UI, outside its parts
--   radios:is(o): for the group; radios:radio(o, key): for each of them
local changes = require("things.changes")
local controls = require("ui.control")

local M = {}

--: Options = { name = String, source = controls.Source, value = Optional(String), set = Function({ String }, {}), disabled = Optional(Boolean), rtl = Boolean }

local Radios = {}
Radios.__index = Radios

-- wants: the one that gets the focus as soon as it can have it.
function M.new() return setmetatable({ wants = nil, changes = changes.new() }, Radios) end

local STEPS = { up = -1, down = 1, left = -1, right = 1 }
--: is(STEPS, Map(String, Number))

function Radios:is(o)
	--: is(o, Options)
	return { role = "radiogroup", name = o.name, disabled = o.disabled }
end
--: is_function(Radios.is, { Radios, Options }, { controls.Is })

function Radios:radio(o, key)
	--: is(o, Options)
	--: is(key, String)
	self.changes:read("")
	local source, chosen = o.source, o.value == key
	return {
		role = "radio", name = source.name(key), checked = chosen and "true" or "false", disabled = o.disabled,
		focusable = chosen or not o.value and source.key_at(1) == key, asks = self.wants == key,
		press = function()
			if not chosen then
				self.wants = key
				self.changes:wrote("")
				o.set(key)
			end
		end,
		focused = function(got)
			if got then self.wants = nil end
		end,
		key = function(e)
			local by = STEPS[e.key or ""]
			if by and o.rtl and (e.key == "left" or e.key == "right") then by = -by end
			local to = by and source.key_at(((source.index_of(key) or 1) + by - 1) % source.count() + 1) or e.text == " " and key or nil
			if not to then return false end
			if to ~= o.value then
				self.wants = to
				self.changes:wrote("")
				o.set(to)
			end
			return true
		end,
	}
end
--: is_function(Radios.radio, { Radios, Options, String }, { controls.Is })

M.Radios = Radios

return M
