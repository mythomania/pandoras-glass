-- Writers of documents (lua/documents): the same test for each impl. What the reader finds in what was written is what was there before, or the writer has said that it's lost.
local comparing = require("documents.document_diff")
local documents = require("documents.document")
local formats = require("documents.formats")
local neighbors = require("pdog_tests.neighbors")
local support = ...
local samples = require("pdog_tests.document_samples")(support)

local function our_reader(world)
	return documents.any_reader(world.tools, { require("documents.markdown").reader(world.tools), require("documents.html").reader(world.tools) })
end
local function original(world, name) return { content = samples.FORMATS[name](world).content, format = formats[name] } end
local function read(world, reader, what) return world.value(function(told) return reader.read(what, told) end) end
local function named(losses)
	local all = {}
	for i, one in ipairs(losses) do all[i] = one.lost_item_description .. (one.identifying_content and ": " .. one.identifying_content:gsub("%s+", " ") or "") .. " (" .. one.reason .. ")" end
	return table.concat(all, "\n")
end

local WRITERS = {
	markdown = function(world) return { writer = require("documents.markdown").writer(world.tools), format = formats.markdown } end,
	html = function(world) return { writer = require("documents.html").writer(world.tools), format = formats.html, loses = "p. 3" } end,
}
return neighbors.each(support, WRITERS, { a_new_document_says_the_same = function(world, own, eq)
	local before = read(world, our_reader(world), original(world, "markdown")).value
	local written = world.value(function(told) return own.writer.write({ format = own.format, title = "Made up", blocks = before.blocks }, told) end)
	local after = read(world, our_reader(world), { content = written.value, format = own.format }).value
	local lost = {}
	for line in (named(comparing.find_data_losses(before.blocks, after.blocks)) .. "\n"):gmatch("([^\n]+)\n") do lost[#lost + 1] = line end
	for _, line in ipairs(lost) do assert(named(written.data_losses):find(line:match("^(.*) %("), 1, true), "lost, and not said: " .. line .. "\nsaid: " .. named(written.data_losses)) end
	eq(after.title, "Made up", "title")
end })
