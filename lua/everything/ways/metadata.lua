-- Shows the metadata of an image as a tree. It's converted to JSON, which the Way for data files displays (docs/metadata.md).
--
--   metadata({ reading, data }) -> a Way. reading: picture.metadata.reading's. data: everything.ways.data's Way
local interpreting = require("picture.metadata.interpreting")
local json = require("web.json")
local readings = require("picture.metadata.reading")
local recognizing = require("media.recognizing")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { reading = readings.Reading, data = way.Way }

-- For files in a folder, whose content hasn't been read yet.
local ENDINGS = {} --: is(ENDINGS, Set(String))
for one in ("png apng jpg jpeg jpe jfif webp gif tif tiff heic heif avif"):gmatch("%S+") do ENDINGS[one] = true end

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			if begins.is ~= "done" or not recognizing.picture(begins.value) then return told(nil) end
			local function read_with(read, hear)
				--: is(read, Function({ results.Told(String) }, {})); is(hear, results.Told(String))
				read(function(content)
					if content.is ~= "done" then return hear(content) end
					o.reading.read(content.value, function(found) hear(results.done(readings.json(found))) end)
				end)
			end
			--: is_function(read_with, { Function({ results.Told(String) }, {}), results.Told(String) }, {})
			read_with(around.read, function(first)
				if first.is ~= "done" then return told(nil) end
				local text = first.value
				-- The most common sections are expanded at first, including their children.
				local opened, saved = {}, around.saved --: is(opened, List(json.Json)); is(saved, Optional(json.Json))
				for _, name in ipairs(interpreting.MOST_COMMON) do
					for _, one in ipairs({ "", "/Settings", "/Character 1", "/Character 2" }) do opened[#opened + 1] = "/0/" .. name .. one end
				end
				if saved == nil then saved = { is = "object", fields = { as = "tree", open = { is = "list", items = opened } } } end
				local function part_of(one)
					--: is(one, thing.Thing)
					return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".json", value = {}, can = {} }
				end
				--: is_function(part_of, { thing.Thing }, { thing.Thing })
				local derived = { is_derived = true, timers = around.timers, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
					did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.data.open(derived, told)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { id = "metadata", shows = "files.file.File", open = open, asked = { action = "show_metadata", fits = function(name, shown_by)
		return shown_by == "picture" or shown_by == nil and ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] == true
	end, title = function(name) return "Metadata of " .. name end } } --: is(own, way.Way)
	return own
end
