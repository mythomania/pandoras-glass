-- Does one order (gpu.orders) from a file on the graphics card, for compare.lua. It runs in LuaJIT for the machine's own C library.
--
--   card.lua ROOT DRIVER ORDER ANSWER: DRIVER: the path of its library. ANSWER: gets the pixels that the order asks for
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
local order = memory.words(read(order_path)):bytes()
local source = { size = order:size(), read = function(into, from, count) into:copy(0, order, from, count) end }
local ticket, answers = require("gpu.orders").run(card, memory, source, { pictures = {}, records = {}, before = {} })
assert(ticket, answers)
assert(ticket:wait(20000) == "done", "the card isn't done after 20 s")
local file = assert(io.open(answer_path, "wb"))
for _, answer in ipairs(answers) do
	file:seek("set", answer.at)
	file:write(answer.room:bytes():text(0, answer.size))
end
file:close()
