-- Knows by its name which reader a source needs.
--
--   sources.read(name, text, include) -> List(commands.description's Command). name: "git-log.1", "pijul.help" (what
--     `pijul --help` printed; "pijul record.help" is that of `pijul record`) or "hg.fish". include: as in commands.roff
local description = require("commands.description")
local fish = require("commands.fish")
local plain = require("commands.plain")
local reading = require("commands.reading")
local roff = require("commands.roff")

local M = {}

function M.read(name, text, include)
	--: is(name, String)
	--: is(text, String)
	--: is(include, Function({ String }, { Optional(String) }))
	name = name:match("[^/]*$") or name
	local called = name:match("^(.*)%.help$")
	if called then
		local words = {}
		for word in called:gmatch("%S+") do words[#words + 1] = word end
		return reading(plain(text), words, name)
	end
	if name:find("%.fish$") then return fish(text, name) end
	return reading(roff(text, include), {}, name)
end
--: is_function(M.read, { String, String, Function({ String }, { Optional(String) }) }, { List(description.Command) })

return M
