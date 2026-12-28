-- bench.lua <parser.lua> <passes> <file>...: the time to parse all files, after a first pass, and the memory it takes.
-- The parser is a module with a function `parse`.
local outside = ...
local parser = outside.load(outside.arguments[1])()
local sources, bytes = {}, 0
for index = 3, #outside.arguments do
	sources[#sources + 1] = outside.read(outside.arguments[index])
	bytes = bytes + #sources[#sources]
end

local function pass(keep)
	for index = 1, #sources do
		local tree = assert(parser.parse(sources[index]))
		if keep then
			keep[index] = tree
		end
	end
end
local function collect()
	outside.collectgarbage()
	outside.collectgarbage()
	return outside.collectgarbage("count") / 1024
end
local function time(run)
	collect()
	local start = outside.clock()
	run()
	return (outside.clock() - start) * 1000
end

local first = time(pass)
local times = {}
for index = 1, tonumber(outside.arguments[2]) do
	times[index] = time(pass)
end
table.sort(times)

local before, keep = collect(), {}
pass(keep)
local retained = collect() - before
keep = nil
before = collect()
outside.collectgarbage("stop")
pass()
local allocated = outside.collectgarbage("count") / 1024 - before

outside.print(("%d files, %.1f MB: first %.1f ms, then median %.1f ms (%.1f to %.1f); trees %.1f MB, allocated %.1f MB"):format(
	#sources, bytes / 1e6, first, times[math.ceil(#times / 2)], times[1], times[#times], retained, allocated))
