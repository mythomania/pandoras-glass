-- The names of characters that come with the program, which are unpacked when somebody first asks for them.
--
--   character_names({ read_file, memory, root }) -> names() -> unicode.names' Names. root: the folder of the program
local inflate = require("inflate")
local memories = require("bind.memory")
local names = require("unicode.names")

local MAX_LIST_SIZE = 2 ^ 24

--: Options = { read_file = Function({ String }, { Optional(String) }), memory = memories.Memory, root = String }

return function(o)
	--: is(o, Options)
	local known = nil --: is(known, Optional(names.Names))
	return function()
		local now = known
		if not now then
			local packed = o.read_file(o.root .. "/data/unicode/names.txt.gz")
			now = names.new(packed and inflate(o.memory).decompress(packed, MAX_LIST_SIZE) or "")
			known = now
		end
		return now
	end
end
