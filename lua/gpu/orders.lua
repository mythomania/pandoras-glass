-- What the process that has the lists tells the one that has the card, as
-- bytes: pictures by numbers of its own, records and pixels, and the steps of
-- gpu.card. One writes it (draw.on_card), the other does it.
--
--   orders.pack(memory, words, bytes, steps) -> Bytes. words: UInt32s, of which
--     the first `count` count; steps: a list of numbers that `code` made
--   orders.code[kind](out, ...) adds one of these steps to out:
--     picture(out, id, kind, w, h), kind as gpu.card has it; gone(out, id)
--     upload(out, into, at, x, y, w, h): at: the word where its pixels begin
--     copy(out, from, into, x, y, w, h, to_x, to_y)
--     draw(out, into, x, y, w, h, clear, items, left, top, draws): items: the word at
--       which they begin; draws: { first, count, masks, picture, behind,
--       replaces, ... }, six numbers for each, 0 for no picture
--     read(out, from, x, y, w, h, at): answered with these pixels, which belong
--       at that byte of the caller's memory
--   orders.run(card, memory, bytes, pictures) -> a Ticket and the Answers, or
--     nil and why not. pictures: by their numbers, from one order to the next
local gpu = require("gpu.card")
local memories = require("bind.memory")

--: local Bytes = memories.Bytes
--: local Card = gpu.Card
--: local Picture = gpu.Picture
--: local Room = gpu.Room
--: local Ticket = gpu.Ticket
--: local Step = gpu.Step
--: local Draw = gpu.Draw
--: Answer = { room = Room, at = Number, size = Number }

local PICTURE, GONE, UPLOAD, COPY, DRAW, READ = 1, 2, 3, 4, 5, 6
local KINDS = { "mask", "color" }
local HEAD = 3 -- how many steps' numbers, words of data, a sign that it's an order
local SIGN = 0x6f726431
local FIELDS = 6

local M = {}

local function add(out, ...)
	--: is(out, List(Number))
	for _, value in ipairs({ ... }) do out[#out + 1] = value end
end

M.code = {
	picture = function(out, id, kind, w, h) add(out, PICTURE, id, kind == "mask" and 1 or 2, w, h) end,
	gone = function(out, id) add(out, GONE, id) end,
	upload = function(out, into, at, x, y, w, h) add(out, UPLOAD, into, at, x, y, w, h) end,
	copy = function(out, from, into, x, y, w, h, to_x, to_y) add(out, COPY, from, into, x, y, w, h, to_x, to_y) end,
	draw = function(out, into, x, y, w, h, clear, items, left, top, draws)
		--: is(clear, Boolean)
		--: is(draws, List(Number))
		add(out, DRAW, into, x, y, w, h, clear and 1 or 0, items, left, top, #draws / FIELDS)
		for _, value in ipairs(draws) do out[#out + 1] = value end
	end,
	read = function(out, from, x, y, w, h, at) add(out, READ, from, x, y, w, h, at) end,
}

function M.pack(memory, words, count, steps)
	--: is(memory, memories.Memory)
	--: is(words, memories.UInt32s)
	--: is(count, Number)
	--: is(steps, List(Number))
	local all = memory.UInt32s(HEAD + #steps + count)
	all:set(0, SIGN)
	all:set(1, #steps)
	all:set(2, count)
	for index, value in ipairs(steps) do all:set(HEAD + index - 1, value % 2 ^ 32) end
	all:copy(HEAD + #steps, words, 0, count)
	return all:bytes()
end

function M.run(card, memory, bytes, pictures)
	--: is(card, Card)
	--: is(memory, memories.Memory)
	--: is(bytes, Bytes)
	--: is(pictures, Map(Number, Picture))
	local all = memory.UInt32s(math.floor(bytes:size() / 4))
	all:bytes():copy(0, bytes, 0, 4 * all:size())
	if all:size() < HEAD or all:get(0) ~= SIGN or HEAD + all:get(1) + all:get(2) ~= all:size() then return nil, "this is no order" end
	local at, stop = HEAD, HEAD + all:get(1)
	local data, why = card:buffer(all:part(stop, all:get(2)):bytes())
	if not data then return nil, why end
	local records = data
	local function number()
		if at >= stop then error("this order isn't whole", 0) end
		at = at + 1
		return all:get(at - 1)
	end
	local function signed()
		local value = number()
		return value < 2 ^ 31 and value or value - 2 ^ 32
	end
	local function picture()
		local id = number()
		return pictures[id] or error("there is no picture " .. id, 0)
	end
	local steps, rooms, gone = {}, {}, {}
	--: is(steps, List(Step)); is(rooms, List(Answer)); is(gone, List(Picture))
	while at < stop do
		local kind = number()
		if kind == PICTURE then
			local id, what, w, h = number(), KINDS[number()] or "", number(), number()
			if pictures[id] then error("there is a picture " .. id .. " already", 0) end
			local new, trouble = card:picture(what, w, h)
			if not new then return nil, trouble end
			pictures[id] = new
		elseif kind == GONE then
			local id = number()
			gone[#gone + 1], pictures[id] = pictures[id], nil
		elseif kind == UPLOAD then
			steps[#steps + 1] = { kind = "upload", into = picture(), from = records, parts = { { at = 4 * number(), x = number(), y = number(), w = number(),
				h = number() } } }
		elseif kind == COPY then
			steps[#steps + 1] = { kind = "copy", from = picture(), into = picture(), x = number(), y = number(), w = number(), h = number(), to_x = number(),
				to_y = number() }
		elseif kind == DRAW then
			local step = { kind = "draw", into = picture(), x = number(), y = number(), w = number(), h = number(), clear = number() == 1, records = records,
				items = number(), left = signed(), top = signed(), draws = {} }
			--: is(step, gpu.Drawing)
			for index = 1, number() do
				local first, count, masks, own, behind, replaces = number(), number(), number(), number(), number(), number()
				local draw = { first = first, count = count, masks = pictures[masks], picture = pictures[own], behind = pictures[behind], replaces = replaces == 1 }
				--: is(draw, Draw)
				step.draws[index] = draw
			end
			steps[#steps + 1] = step
		elseif kind == READ then
			local step_from, x, y, w, h, place = picture(), number(), number(), number(), number(), number()
			local room, trouble = card:room(w * h * 4)
			if not room then return nil, trouble end
			rooms[#rooms + 1] = { room = room, at = place, size = w * h * 4 }
			steps[#steps + 1] = { kind = "read", from = step_from, x = x, y = y, w = w, h = h, into = room }
		else
			error("there is no step " .. kind, 0)
		end
	end
	local ticket, trouble = card:run(steps)
	-- What was drawn with them in this order keeps them for so long.
	for _, one in ipairs(gone) do card:let_go(one) end
	card:give_back(data)
	if not ticket then return nil, trouble end
	return ticket, rooms
end
--: is_function(M.run, { Card, memories.Memory, Bytes, Map(Number, Picture) }, { Optional(Ticket), Optional(OneOf(String, List(Answer))) })

return M
