-- Shows a file that contains files, such as a ZIP, as the folder that is in it (docs/archives.md). What shows it is the Way for folders.
--
--   archive({ folder }) -> { way, other }. folder: everything.ways.folder's Way
--     way: for what is opened as an archive
--     other(fits, kind, first) -> the Other (everything.ways.also) of a file that opens as something else. fits(begins): whether it has this view, by its first way.BEGINS bytes. kind, first: as the Other has them
local also = require("everything.ways.also")
local disk = require("everything.disk")
local kinds = require("files.kinds")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { folder = way.Way }
--: Archive = { way = way.Way, other = Function({ Function({ String }, { Boolean }), Optional(Function({ way.Around }, { Optional(also.Kind) })), Optional(Function({ way.Around }, { Boolean })) }, { also.Other }) }

local KIND = "folders.folder.Folder"

return function(o)
	--: is(o, Options)
	-- hear: the folder that is in the file, or nil and why there is none.
	local function look(around, hear)
		--: is(around, way.Around); is(hear, Function({ Optional(thing.Thing), String }, {}))
		local folder_at = disk.inside_at_of(around.reach, thing.place(around.thing.at))
		if not folder_at then return hear(nil, "") end
		around.reach.find(folder_at, function(found)
			if found.is ~= "done" then
				return hear(nil, results.why(found))
			end
			local one = thing.read(around.types, found.value.type, found.value.value)
			local part = one and thing.part(around.types, one, KIND)
			if not part then return hear(nil, "") end
			hear({ at = folder_at, seen = found.value.at, type = part.type, name = around.thing.name, value = part.value, can = part.can }, "")
		end)
	end
	--: is_function(look, { way.Around, Function({ Optional(thing.Thing), String }, {}) }, {})
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		look(around, function(folder, why)
			if not folder then
				-- Of what is an archive by its name, people want to know why it doesn't open as one.
				if why ~= "" and kinds.of(around.thing.name) == "archive" then around.refuse(why) end
				return told(nil)
			end
			-- This table was made for this call alone, and the Way for folders always shows something once the folder was found.
			around.part = folder
			o.folder.open(around, told)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { id = "archive", shows = "files.file.File", open = open } --: is(own, way.Way)
	local function other(fits, kind, first)
		--: is(fits, Function({ String }, { Boolean })); is(kind, Optional(Function({ way.Around }, { Optional(also.Kind) }))); is(first, Optional(Function({ way.Around }, { Boolean })))
		local out = { as = "archive", action = "as_archive", open = function(around, told)
			look(around, function(folder)
				if not folder then return told(nil) end
				-- As `around`, but of the folder, and with names and a state of its own.
				local derived = { is_draft = false, tried_background = around.tried_background, timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to,
					follow_link = around.follow_link, confirm = around.confirm, kept_view = around.kept_view, keep_view = around.keep_view, files = around.files, list = around.list, steps_in = around.steps_in, is_cut = around.is_cut, sample = around.sample, written = around.written, arrange = around.arrange, arrange_all = around.arrange_all, is_still = around.is_still, starts_still = around.starts_still, change_files = around.change_files,
					make_room = around.make_room, window_size = around.window_size, press = around.press, thing = around.thing, part = folder, saved = also.saved_of(around, "archive"), reach = around.reach, types = around.types, person = around.person,
					kept = around.kept:under("archive"), now_ms = around.now_ms, log = around.log, say = around.say, begins = around.begins, read = around.read, read_again = around.read_again, replace = around.replace, note = around.note, label = around.label,
					key = around.key, sign = around.sign, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again, did = around.did, keep = around.keep,
					copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.folder.open(derived, told)
			end)
		end, offers = function(_, begins, hear) hear(fits(begins)) end, shares = false, blocked = "", cant = "Can't show the file as an archive: it can't be read.", first = first, kind = kind } --: is(out, also.Other)
		return out
	end
	--: is_function(other, { Function({ String }, { Boolean }), Optional(Function({ way.Around }, { Optional(also.Kind) })), Optional(Function({ way.Around }, { Boolean })) }, { also.Other })
	return { way = own, other = other }
end
