-- Shows what a file says about itself in its headers, as a tree: the facts first, then everything else, with lists that "Show as table" sorts.
-- For files that have no view of their own: model weights (weights.reading) and programs (executables.reading). What a reading finds is converted
-- to JSON, which the Way for data files displays, as everything.ways.metadata does for images. The file is never read whole.
--
--   facts({ id, data, reading, picture_of }) -> { shown, asked }: two Ways. data: everything.ways.data's Way
--     shown: what opening such a file shows. asked: the same in a window of its own, with "Show metadata": for a file in a folder, and for one
--       that another Way shows, such as a program that is also an archive
--     reading: is_named(name), matches(begins), show(file, name, told): told(done({ json, open })), done(nil) for another format, or failed with the reason as a fragment
--       icon(file, told): told(done(the bytes of an image file)) or done(nil), for the preview in lists; nil: these have no previews
--     also_fits(name, at): whether "Show metadata" is offered for a file that another Way shows though it isn't named as one of these; nil: never
--     picture_of(bytes, side, told): decodes an image file to at most `side` pixels: told(image or nil)
local file_at = require("everything.file_at")
local files = require("files.file")
local json = require("web.json")
local entries = require("picture.metadata.entries")
local raster = require("draw.raster")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: local Shown = entries.Shown
--: Reading = {
--:   is_named = Function({ String }, { Boolean }),
--:   matches = Function({ String }, { Boolean }),
--:   show = Function({ files.File, Optional(String), results.Told(Optional(Shown)) }, { results.Running }),
--:   icon = Optional(Function({ files.File, results.Told(Optional(String)) }, { results.Running })),
--: }
--: Options = {
--:   id = String,
--:   data = way.Way,
--:   reading = Reading,
--:   also_fits = Optional(Function({ String, String }, { Boolean })),
--:   picture_of = Optional(Function({ String, Number, Function({ Optional(raster.Image) }, {}) }, {})),
--: }
--: Ways = { shown = way.Way, asked = way.Way }

return function(o)
	--: is(o, Options)
	local reading = o.reading
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			local name = around.thing.name
			local is_named = reading.is_named(name)
			if begins.is ~= "done" or not is_named and not reading.matches(begins.value) then return told(nil) end
			local file = file_at.new({ reach = around.reach, types = around.types, shows = "files.file.File", at = around.at })
			local unfolded = {} --: is(unfolded, List(json.Json))
			local function read(hear)
				--: is(hear, results.Told(String))
				file.look(function(looked)
					if looked.is ~= "done" then return hear(looked) end
					reading.show(looked.value, name, function(found)
						if found.is ~= "done" then return hear(found) end
						local own = found.value
						if not own then return hear(results.failed("unsupported file type")) end
						unfolded = {}
						for i, one in ipairs(own.open) do unfolded[i] = one end
						hear(results.done(own.json))
					end)
				end)
			end
			--: is_function(read, { results.Told(String) }, {})
			read(function(first)
				if first.is ~= "done" then
					-- A file that only begins like one of these by chance is left to the other Ways without a word.
					if is_named then around.refuse("Can't read “" .. name .. "”: " .. results.why(first) .. ".") end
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
				local derived = { is_draft = false, is_derived = true, timers = around.timers, tried_background = around.tried_background, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = read,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
					did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.data.open(derived, told)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local icon, picture_of = reading.icon, o.picture_of
	local small = nil --: is(small, Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {})))
	if icon and picture_of then
		small = function(begins, _, side, told, of)
			--: is(begins, String); is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
			if not reading.matches(begins) then return told(nil) end
			file_at.new({ reach = of.reach, types = of.types, shows = "files.file.File", at = function() return of.at end }).look(function(looked)
				if looked.is ~= "done" then return told(nil) end
				icon(looked.value, function(found)
					local image = found.is == "done" and found.value or nil
					if not image then return told(nil) end
					picture_of(image, side, function(picture) told(picture and { picture = picture, is_shaped = true } or nil) end)
				end)
			end)
		end
	end
	local shown = { id = o.id, shows = "files.file.File", open = open, small = small } --: is(shown, way.Way)
	local asked = { id = o.id .. "_metadata", shows = "files.file.File", open = open, asked = { action = "show_metadata", control = "info", fits = function(name, shown_by, at)
		local also = o.also_fits
		return shown_by ~= o.id and (reading.is_named(name) or shown_by ~= nil and also ~= nil and also(name, at))
	end, title = function(name) return "Metadata of " .. name end } } --: is(asked, way.Way)
	local both = { shown = shown, asked = asked } --: is(both, Ways)
	return both
end
