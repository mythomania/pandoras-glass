-- One struct that says its own size, with descriptors after it: how they go through a socket (cmsg(3)). Works on its memory
-- as numbers of 32 bits, whose places are checked, so a mistake here can mix up descriptors, but not memory.
--
-- records(layout) -> { room, write, read }. layout: { head, size_at, constants }:
--   head: the bytes up to the first descriptor. size_at: where its own size is. constants: { at, value }: what other
--   fields have to be. All places count in 32 bits, except for head
local ceil = math.ceil

--: Constant = { at = Number, value = Number }
--: Shape = { head = Number, size_at = Number, constants = List(Constant) }
--: Words = { get = Method({ Number }, { Number }), set = Method({ Number, Number }, {}) }

-- What follows a struct begins at a multiple of 8.
local function up(size)
	--: is(size, Number)
	return ceil(size / 8) * 8
end

return function(layout)
	--: is(layout, Shape)
	local head = up(layout.head)
	local records = {}

	-- The bytes that `count` descriptors need.
	function records.room(count)
		--: is(count, Number)
		return head + up(count * 4)
	end

	-- Writes the struct, which is all zeros before. Returns its length in bytes.
	function records.write(words, numbers)
		--: is(words, Words); is(numbers, List(Number))
		if #numbers == 0 then
			return 0
		end
		for _, constant in ipairs(layout.constants) do
			words:set(constant.at, constant.value)
		end
		words:set(layout.size_at, head + #numbers * 4)
		for index, number in ipairs(numbers) do
			words:set(head / 4 + index - 1, number)
		end
		return records.room(#numbers)
	end

	-- The numbers in what C wrote into the first `length` bytes.
	function records.read(words, length)
		--: is(words, Words); is(length, Number)
		local numbers = {}
		--: is(numbers, List(Number))
		local at = 0
		while at + head <= length do
			local size = words:get(at / 4 + layout.size_at)
			if size < head or at + size > length then
				break
			end
			local is_ours = true
			for _, constant in ipairs(layout.constants) do
				is_ours = is_ours and words:get(at / 4 + constant.at) == constant.value
			end
			for index = 0, is_ours and math.floor((size - head) / 4) - 1 or -1 do
				numbers[#numbers + 1] = words:get((at + head) / 4 + index)
			end
			at = at + up(size)
		end
		return numbers
	end

	return records
end
