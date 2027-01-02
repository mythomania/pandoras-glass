-- Which of Khronos' rules for the calls there are (data/vulkan/usage) is held by what. data/vulkan/held says it for each one, and
-- was read through once by hand. This stops if a rule is new or gone, as after an update of the excerpt: then somebody has to
-- read it, and write down what holds it.
--
--   luajit lua/gpu/from_khronos/rules.lua [LAYERS]
--
-- LAYERS: the source of Khronos' validation layers. With it, this also checks that they look at all those that only they hold.
local layers = arg[1]

local MEANS = {
	{ "registry", "The registry has it, too: types, lengths, allowed values, what comes from the same card. The bindings hold it" },
	{ "bound", "The bindings refuse it, or keep what is still needed: lua/bind" },
	{ "constant", "It's about what lua/gpu/from_khronos/allowed_calls.lua leaves out, such as extensions, or always says the same way" },
	{ "start", "The calls that open a card: the same each time, and the layers look at them" },
	{ "compared", "lua/gpu/vulkan_device.lua compares the numbers before the call" },
	{ "derived", "lua/gpu/vulkan_device.lua works it out from what is read and written" },
	{ "same", "lua/gpu/vulkan_device.lua makes these calls in one way in one place, whatever is drawn" },
	{ "exported", "The dma-buf is one that another process of pdog exported on the same card: lua/linux/shared_gpu_image_pool.lua compares the cards" },
	{ "read", "lua/gpu/shader_termination.lua reads it off the compiled shader, and refuses others" },
}
local known, count = {}, {}
for _, one in ipairs(MEANS) do count[one[1]] = 0 end
for line in io.lines("data/vulkan/held") do
	local how, id = line:match("^(%l+)\t(%S+)$")
	if how then
		assert(count[how], how)
		assert(not known[id], id .. " is there twice")
		known[id] = how
	end
end
local missing, all = {}, 0
local texts = {}
for line in io.lines("data/vulkan/usage") do
	local id, text = line:match("^VUID%-(%S+)\t(.*)")
	if id then
		all, texts[id] = all + 1, text
		if known[id] then count[known[id]] = count[known[id]] + 1 else missing[#missing + 1] = id .. "\t" .. text end
	end
end
for id in pairs(known) do assert(texts[id], id .. " isn't a rule any more") end
if #missing > 0 then error("no rule covers these:\n" .. table.concat(missing, "\n"), 0) end

if layers then
	local seen = {}
	local files = assert(io.popen("find '" .. layers .. "/layers' \\( -name '*.cpp' -o -name '*.h' \\) ! -name '*validation_error_messages*' ! -path '*/gpuav/*'"))
	for path in files:lines() do
		for line in io.lines(path) do
			-- What is only mentioned in a comment isn't looked at.
			for id in line:gsub("//.*", ""):gmatch("VUID%-([%w_%-%.]+)") do seen[id] = true end
		end
	end
	files:close()
	for id, how in pairs(known) do assert(how ~= "start" or seen[id], id .. ": the layers don't look at it") end
end

for _, one in ipairs(MEANS) do print(("%5d  %-9s %s"):format(count[one[1]], one[1], one[2])) end
print(("%5d"):format(all))
