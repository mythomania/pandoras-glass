-- What the locked processes of lua/pdog_tests/locked_test.lua do: whatever the text of a question says.
local message = require("sandboxed_process.message")

local child = require("sandboxed_process.child")

return function(sys)
	--: is(sys, child.ModulePlatform({}))
	local memory = sys.memory
	return function()
		return function(numbers, text)
			if text == "echo" then
				return numbers, text
			elseif text == "copy" then
				local room = memory.Bytes(numbers[1])
				local n = assert(sys.input_file.read(numbers[2], room))
				return { n, sys.shared_memory.write(numbers[3], room:subarray(0, n)) and n or -1 }, ""
			elseif text == "fail" then
				error("this film\nhas no pictures", 0)
			elseif text == "too_large" then
				return { 2 ^ 60 }, ""
			elseif text == "forever" then
				while true do end
			elseif text == "nonsense" then
				sys.write_bytes(("x"):rep(message.SIZE_BYTES))
			elseif text == "unasked" then
				sys.write_bytes(message.serialize("a", {}, ""))
			elseif text == "fill" then
				local all = {}
				while true do all[#all + 1] = ("x"):rep(2 ^ 20) .. #all end
			end
			return {}, ""
		end
	end
end
