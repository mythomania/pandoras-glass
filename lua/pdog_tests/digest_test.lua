-- SHA-256 in pieces against web.hash, which has the examples of the standard.
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq, memory = support.eq, support.memory
local digest, hash = require("object_store.incremental_sha256"), require("web.hash")
local T = {}

function T.pieces_give_what_the_whole_gives()
	for _, size in ipairs({ 0, 1, 55, 56, 63, 64, 65, 119, 120, 128, 1000, 200000 }) do
		local text = ("Some bytes \0\255, and more of them. "):rep(math.ceil(size / 30)):sub(1, size)
		for _, piece in ipairs({ 64, 640, 131072 }) do
			local one = digest(memory)
			for at = 1, size, piece do
				local part = text:sub(at, at + piece - 1)
				local bytes = memory.Bytes(#part)
				bytes:write_string(0, part)
				one.add_memory_bytes(bytes, #part)
			end
			eq(hash.hex_from_bytes(one.finish_hash()), hash.hex_from_bytes(hash.sha256(text)), tostring(size))
		end
	end
end

return T
