-- What the process that has the card runs: LuaJIT for the machine's own C
-- library, started with what gpu.drivers names. It is outside (sandbox.lua)
-- and nothing checks it, so it only puts together what is.
--
--   start.lua ROOT DRIVER ORDER ANSWER
--
-- For now it does one order (gpu.orders) from the file ORDER, and writes the
-- pixels that it asks for to ANSWER.
local root, driver, order_path, answer_path = ...

dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/").install()
local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local vk, memory = dofile(root .. "/lua/card.lua")(root, driver)
local gpu = require("gpu.card")(vk, memory, { vertex = read(root .. "/data/shaders/quad.vert.spv"),
	fragment = read(root .. "/data/shaders/item.frag.spv") })
local list = assert(gpu.list())
assert(list[1], "there is no card")
io.stderr:write("on ", list[1].name, "\n")
local card = assert(gpu.open(1))
local ticket, rooms = require("gpu.orders").run(card, memory, memory.words(read(order_path)):bytes(), {})
assert(ticket, rooms)
assert(ticket:wait(20000) == "done", "the card isn't done after 20 s")
local file = assert(io.open(answer_path, "wb"))
for _, room in ipairs(rooms) do
	local bytes = room:bytes()
	file:write(bytes:text(0, room.size))
end
file:close()
