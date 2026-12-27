-- Shows what a file of model weights (GGUF, safetensors) says about itself, as a tree: the facts, its metadata, and its tensors, which "Show as table" lists.
-- It's converted to JSON, which the Way for data files displays, as everything.ways.metadata does for images. Only the file's header is read (weights.reading).
--
--   weights({ data }) -> { shown, asked }: two Ways. data: everything.ways.data's Way
--     shown: what opening such a file shows, as it has no other view. asked: the same for a file in a folder, with "Show metadata"
local file_at = require("everything.file_at")
local json = require("web.json")
local readings = require("weights.reading")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { data = way.Way }
--: Ways = { shown = way.Way, asked = way.Way }

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			local name = around.thing.name
			local is_named = readings.is_named(name)
			if begins.is ~= "done" or not is_named and not readings.matches(begins.value) then return told(nil) end
			local file = file_at.new({ reach = around.reach, types = around.types, shows = "files.file.File", at = around.at })
			local unfolded = {} --: is(unfolded, List(json.Json))
			local function read(hear)
				--: is(hear, results.Told(String))
				file.look(function(looked)
					if looked.is ~= "done" then return hear(looked) end
					readings.read(looked.value, name, function(found)
						if found.is ~= "done" then return hear(found) end
						local own = found.value
						if not own then return hear(results.failed("not a GGUF or safetensors file")) end
						unfolded = {}
						for i, one in ipairs(own.open) do unfolded[i] = one end
						hear(results.done(readings.write_json(own)))
					end)
				end)
			end
			--: is_function(read, { results.Told(String) }, {})
			read(function(first)
				if first.is ~= "done" then
					-- A file that only begins like one of these by chance is left to the other Ways without a word.
					if is_named or begins.value:sub(1, 4) == "GGUF" then around.refuse("Can't read “" .. name .. "”: " .. results.why(first) .. ".") end
					return told(nil)
				end
				local text = first.value
				local saved = around.saved --: is(saved, Optional(json.Json))
				if saved == nil then saved = { is = "object", fields = { as = "tree", open = { is = "list", items = unfolded } } } end
				local function part_of(one)
					--: is(one, thing.Thing)
					return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".json", value = {}, can = {} }
				end
				--: is_function(part_of, { thing.Thing }, { thing.Thing })
				local derived = { is_draft = false, is_derived = true, timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = read,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
					did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.data.open(derived, told)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local shown = { id = "weights", shows = "files.file.File", open = open } --: is(shown, way.Way)
	local asked = { id = "weights_metadata", shows = "files.file.File", open = open, asked = { action = "show_metadata", control = "info", fits = function(name, shown_by)
		return shown_by == nil and readings.is_named(name)
	end, title = function(name) return "Metadata of " .. name end } } --: is(asked, way.Way)
	local both = { shown = shown, asked = asked } --: is(both, Ways)
	return both
end
