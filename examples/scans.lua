-- Scanned pages, with who is on them and what is said there. Everything that a person does is kept in a store at once. It is started by
-- examples/run.lua, with pictures.
--
-- The picture has a mark for each character and for each line of dialogue, and beside it is a table with a row for each. A chosen row is a chosen
-- mark, and has what can be done with it. Who is on a page is an entry of a wiki, which is only a title and a text here.
-- What is said comes from a program that only stands in for one that reads (example.scan_reader). A person corrects it, and what the program said
-- stays beside that.
--
--   scans(options) -> { root, kept, page, keep, close }; options as below. page(): what there is to see. keep(): has what is open stored, for
--     the next start; what is half typed is still there then, and so is an open dialog
--
-- In the store (docs/store.md, "Parts and large contents"):
--   page: kind, title, image; width, height: of the image, as this program found them. The same file is always the same page. If it has changed, the page has another scan
--   mark: kind, of, shows: entries. where, on: if it isn't about the page as a whole
--   line: kind, of, text, where, on; order: a number
--   entry: kind, title, text
--   What is open is on a thing of the program's own (keep, below).
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local keeping = require("ui.kept")
local larges = require("picture.large")
local lists = require("ui.list")
local look = require("example.scan_look")
local looks = require("ui.looks")
local owns = require("example.own")
local pictures = require("picture.picture")
local places = require("things.places")
local property = require("finding.property")
local planes = require("ui.plane")
local reader = require("example.scan_reader")
local shown = require("ui.shown")
local source = require("film.source")
local stores = require("things.store")
local things = require("ui.things")

--: extends(larges.Large, shown.Large)

-- keeper: own's, for the pictures, and for the program that reads. open: linux.system's open_picture.
--: Options = { person = elements.Person, keeper = stores.Keeper, own = owns.Own, paths = List(String), now_ms = Function({}, { Number }), open = Function({ source.From, pictures.Opened }, { pictures.Request }) }
-- hash: of the scan that is there, or being opened.
--: Open = { hash = String, request = Optional(pictures.Request), picture = Optional(pictures.Picture), large = Optional(larges.Large), why = Optional(String) }
-- For whom entries are being chosen: a mark that is there, or a new one, at area or without one. entries: those chosen by now, in their order.
--: Choosing = { mark = Optional(String), area = Optional(planes.Area), entries = List(String) }

-- edit(line), turn_to(page): by id.
--: Acts = { edit = Function({ String }, {}), choose_who = Function({ Choosing }, {}), delete = Function({}, {}), turn_to = Function({ String }, {}) }
-- Of a button.
--: More = { label = Optional(String), keys = Optional(List(String)), off = Optional(Boolean), opens = Optional(String), closes = Optional(String) }

-- The key of the choice in a list that stands for none.
local ANYBODY = "-"

return function(o)
	--: is(o, Options)
	local keeper, own, store, noted = o.keeper, o.own, o.own.person, changes.new()
	local was_open = own.program.named("scans")
	local kept = keeping.new(own:ui(was_open))
	-- What was so when this was open last; nil if there was nothing.
	local function was(name)
		--: is(name, String)
		local text = was_open.text(name) or ""
		return text ~= "" and text or nil
	end
	--: is_function(was, { String }, { Optional(String) })
	-- What this example did, and nothing of what others did, can be undone.
	local doing = store.doing("scans")
	-- current: the page, which may not have been written yet; so it's kept as a thing, as the store tells nobody when an id begins to be one.
	local current, open, choosing, trouble = nil, nil, nil, ""
	--: is(current, Optional(stores.Thing))
	--: is(open, Optional(Open))
	--: is(choosing, Optional(Choosing))
	-- editing: the line whose text is being typed. entry: the one that is shown. pages: whether pages are being searched, and by whom.
	local editing, entry, pages, by, is_marked = nil, was("entry"), was_open.flag("pages") == true, was("by") or ANYBODY, was_open.flag("marks") ~= false
	--: is(editing, Optional(String))
	--: is(entry, Optional(String))

	local function wrong(why)
		--: is(why, Optional(String))
		trouble = why or ""
		noted:wrote("trouble")
	end
	--: is(wrong, stores.Ended)
	local function change(words, f)
		--: is(words, String)
		--: is(f, Function({}, {}))
		if trouble ~= "" then wrong(nil) end
		own:change(doing, { words }, f, function(why) if why then wrong(why) end end)
	end
	--: is_function(change, { String, Function({}, {}) }, {})
	local function thing_of(id)
		--: is(id, Optional(String))
		local thing = id and store.thing(id)
		return thing and not thing.is_gone() and thing or nil
	end
	--: is_function(thing_of, { Optional(String) }, { Optional(stores.Thing) })
	local function page_now()
		noted:read("page")
		return current and not current.is_gone() and current or nil
	end
	--: is_function(page_now, {}, { Optional(stores.Thing) })
	local function title_of(thing)
		--: is(thing, stores.Thing)
		local title = thing.text("title") or ""
		return title ~= "" and title or "Without a title"
	end

	-- What is on the page -----------------------------------------------------------------------------

	local function area_of(part)
		--: is(part, stores.Thing)
		local where = part.text("where")
		return where and places.read(where).area or nil
	end
	--: is_function(area_of, { stores.Thing }, { Optional(places.Area) })
	-- Whether its place is on another scan than the one that the page has now.
	local function is_older(part)
		--: is(part, stores.Thing)
		local page, on = page_now(), part.content("on")
		local image = page and page.content("image")
		return on ~= nil and (not image or image.hash ~= on.hash)
	end

	--: Part = { thing = stores.Thing, is_line = Boolean, order = Number }
	-- Characters first, then what is said, in its order.
	local function parts_now()
		local page, all = page_now(), {}
		--: is(all, List(Part))
		for _, part in ipairs(page and page.parts() or {}) do
			local kind = part.text("kind")
			if kind == "mark" or kind == "line" then all[#all + 1] = { thing = part, is_line = kind == "line", order = part.number("order") or math.huge } end
		end
		table.sort(all, function(a, b)
			--: is(a, Part)
			--: is(b, Part)
			if a.is_line ~= b.is_line then return b.is_line end
			if a.order ~= b.order then return a.order < b.order end
			return a.thing.id < b.thing.id
		end)
		return all
	end
	--: is_function(parts_now, {}, { List(Part) })
	local known = nil
	--: is(known, Optional(List(Part)))
	local listener = changes.reader(function()
		known = nil
		noted:wrote("parts")
	end)
	local function parts()
		noted:read("parts")
		local all = known
		if not all then
			local now, why = changes.reading(listener, parts_now)
			all = now or error(why or "nothing was returned", 0)
			known = all
		end
		return all
	end
	--: is_function(parts, {}, { List(Part) })

	local function name_of(part)
		--: is(part, stores.Thing)
		if part.text("kind") == "line" then return part.text("text") or "" end
		local names = {}
		--: is(names, List(String))
		for i, one in ipairs(part.links("shows")) do names[i] = title_of(one) end
		return names[1] and table.concat(names, ", ") or "Nobody yet"
	end
	--: is_function(name_of, { stores.Thing }, { String })

	-- A list of things by id, for those that a function gives.
	local function source_of(ids, name)
		--: is(ids, Function({}, { List(String) }))
		--: is(name, Function({ String }, { String }))
		return { count = function() return #ids() end, key_at = function(i) return ids()[i] end, index_of = function(key)
			for i, id in ipairs(ids()) do
				if id == key then return i, true end
			end
			return 1, false
		end, name = name }
	end
	--: is_function(source_of, { Function({}, { List(String) }), Function({ String }, { String }) }, { controls.Source })
	local on_page = source_of(function()
		local ids = {}
		--: is(ids, List(String))
		for i, part in ipairs(parts()) do ids[i] = part.thing.id end
		return ids
	end, function(id)
		local part = thing_of(id)
		return part and name_of(part) or ""
	end)

	local choice = kept:choice("parts")
	local plane_name, nothing = "", function() end
	-- What each part of this does for the others, as they need each other.
	local acts = { edit = nothing, choose_who = nothing, delete = nothing, turn_to = nothing }
	--: is(acts, Acts)
	local list = lists.new({ name = "On this page", source = on_page, asked = kept:asking():of(on_page), choice = choice, open = function(ids)
		local part = thing_of(choice.active or ids[1])
		if not part then return end
		if part.text("kind") == "line" then
			acts.edit(part.id)
		else
			local entries = {}
			--: is(entries, List(String))
			for i, one in ipairs(part.links("shows")) do entries[i] = one.id end
			acts.choose_who({ mark = part.id, area = nil, entries = entries })
		end
	end, key = function(e)
		if e.key ~= "delete" or e.again then return false end
		acts.delete()
		return true
	end })
	function acts.delete()
		local chosen = list:chosen()
		if #chosen == 0 then return end
		change("Delete what is marked", function()
			for _, id in ipairs(chosen) do
				local part = thing_of(id)
				if part then part.delete() end
			end
		end)
		list:ask()
	end

	-- What is said --------------------------------------------------------------------------------------

	-- The field of a line. Whatever was typed is kept when somebody goes elsewhere, also to the next line.
	local function typed(id)
		--: is(id, String)
		local line = thing_of(id)
		return kept:field("line " .. id, { text = line and line.text("text") or "", now_ms = o.now_ms })
	end
	--: is_function(typed, { String }, { fields.Field })
	local function finish(id, how)
		--: is(id, String)
		--: is(how, String)
		if editing ~= id then return end
		local text, line = typed(id):text(), thing_of(id)
		editing = nil
		kept:forget("line " .. id)
		noted:wrote("editing")
		if how ~= "escape" and line and text ~= (line.text("text") or "") then
			change("Correct what is said", function()
				local now = thing_of(id)
				if now then now.set("text", text) end
			end)
		end
		if how == "left" then return end
		local index = on_page.index_of(id)
		local after = how == "enter" and index and on_page.key_at(index + 1)
		if after then
			choice:only({ after })
			acts.edit(after)
		else list:ask() end
	end
	--: is_function(finish, { String, String }, {})
	function acts.edit(id)
		--: is(id, String)
		if editing then finish(editing, "left") end
		editing = id
		noted:wrote("editing")
		typed(id):ask()
	end
	-- Puts a line before or after the one that is there now. Only this one says something new, so that a program can still order the others.
	local function move(id, by_one)
		--: is(id, String)
		--: is(by_one, Number)
		local lines, at = {}, 0
		--: is(lines, List(Part))
		for _, part in ipairs(parts()) do
			if part.is_line then lines[#lines + 1] = part end
			if part.thing.id == id then at = #lines end
		end
		local beside, beyond = lines[at + by_one], lines[at + 2 * by_one]
		if not beside or at == 0 then return end
		-- Lines that a person drew may have none.
		local near = beside.order < math.huge and beside.order or at + by_one
		local far = beyond and beyond.order < math.huge and beyond.order or near + by_one
		change("Change the order", function()
			local line = thing_of(id)
			if line then line.set("order", (near + far) / 2) end
		end)
	end
	--: is_function(move, { String, Number }, {})

	-- Areas ---------------------------------------------------------------------------------------------

	local function plane() return kept:plane(plane_name) end
	local function put_area(part, area)
		--: is(part, stores.Thing)
		--: is(area, planes.Area)
		local page = page_now()
		part.set("where", places.area("image", { x = area.x, y = area.y, width = area.w, height = area.h }))
		part.set_content("on", page and page.content("image"))
	end
	local function new_mark()
		plane():give(function(area)
			if area then acts.choose_who({ mark = nil, area = area, entries = {} }) end
		end, nil)
	end
	local function new_line()
		plane():give(function(area)
			if not area then return end
			local line, last = store.new(), 0
			for _, part in ipairs(parts()) do
				if part.is_line and part.order < math.huge then last = math.max(last, part.order) end
			end
			change("Mark a line", function()
				local page = page_now()
				if not page then return end
				line.set("kind", "line")
				line.set_link("of", page)
				line.set("order", last + 1)
				put_area(line, area)
			end)
			choice:only({ line.id })
			acts.edit(line.id)
		end, nil)
	end
	local function change_area(id)
		--: is(id, String)
		local part = thing_of(id)
		local place = part and not is_older(part) and area_of(part)
		local before = place and { x = place.x, y = place.y, w = place.width, h = place.height } or nil
		--: is(before, Optional(planes.Area))
		plane():give(function(area)
			if area then
				change("Change where it is", function()
					local now = thing_of(id)
					if now then put_area(now, area) end
				end)
			end
			list:ask()
		end, before)
	end
	--: is_function(change_area, { String }, {})

	-- Who is on it ----------------------------------------------------------------------------------------

	local function clean(text)
		--: is(text, String)
		return (text:gsub("^%s+", ""):gsub("%s+$", ""))
	end
	--: is_function(clean, { String }, { String })
	local function asked_changed() noted:wrote("asked") end
	local function who_field() return kept:field("who", { now_ms = o.now_ms, changed = asked_changed }) end
	local function found_entries(words)
		--: is(words, String)
		return store.find({ kind = "entry", conditions = property.typed(words), order = "title" })
	end
	function acts.choose_who(new)
		--: is(new, Choosing)
		choosing = new
		kept:forget("who")
		noted:wrote("choosing")
		who_field():ask()
	end
	local function has_chosen(id)
		--: is(id, String)
		for i, one in ipairs(choosing and choosing.entries or {}) do
			if one == id then return i end
		end
		return nil
	end
	--: is_function(has_chosen, { String }, { Optional(Number) })
	local function set_chosen(id, on)
		--: is(id, String)
		--: is(on, Boolean)
		local at, all = has_chosen(id), choosing
		if not all or (at ~= nil) == on then return end
		if at then table.remove(all.entries, at) else all.entries[#all.entries + 1] = id end
		noted:wrote("choosing")
	end
	local function new_entry()
		local title = clean(who_field():text())
		if title == "" then return end
		local one = store.new()
		change("New entry", function()
			one.set("kind", "entry")
			one.set("title", title)
		end)
		set_chosen(one.id, true)
		kept:forget("who")
		asked_changed()
		who_field():ask()
	end
	local function leave_who()
		choosing = nil
		noted:wrote("choosing")
		list:ask()
	end
	local function done_who()
		local all = choosing
		if not all then return end
		local mark = all.mark and thing_of(all.mark) or store.new()
		change("Say who it is", function()
			local page = page_now()
			if not page then return end
			if not all.mark then
				mark.set("kind", "mark")
				mark.set_link("of", page)
				if all.area then put_area(mark, all.area) end
			end
			for _, one in ipairs(mark.links("shows")) do
				if not has_chosen(one.id) then mark.take("shows", one) end
			end
			for i, id in ipairs(all.entries) do
				local one = thing_of(id)
				if one then mark.add("shows", one, ("%04d"):format(i)) end
			end
		end)
		choice:only({ mark.id })
		leave_who()
	end
	-- Enter in the search: the first that is found, or a new one if there is none; without words it's all done.
	local function enter_who(how)
		--: is(how, String)
		if how ~= "enter" then return end
		local words = clean(who_field():text())
		if words == "" then return done_who() end
		local first = found_entries(words).key_at(1)
		if not first then return new_entry() end
		set_chosen(first, true)
		kept:forget("who")
		asked_changed()
		who_field():ask()
	end

	-- An entry, and pages -------------------------------------------------------------------------------------

	local function entry_title(id)
		--: is(id, String)
		local one = thing_of(id)
		return kept:field("entry/title", { text = one and one.text("title") or "", now_ms = o.now_ms })
	end
	--: is_function(entry_title, { String }, { fields.Field })
	local function entry_text(id)
		--: is(id, String)
		local one = thing_of(id)
		return kept:field("entry/text", { text = one and one.text("text") or "", multiline = true, now_ms = o.now_ms })
	end
	--: is_function(entry_text, { String }, { fields.Field })
	local function show_entry(id)
		--: is(id, Optional(String))
		kept:forget("entry")
		entry = id
		noted:wrote("entry")
		if id then entry_text(id):ask() end
	end
	local function keep_entry()
		local id = entry
		if not id then return end
		local title, text = clean(entry_title(id):text()), entry_text(id):text()
		local one = thing_of(id)
		if one and (title ~= (one.text("title") or "") or text ~= (one.text("text") or "")) then
			change("Write an entry", function()
				local now = thing_of(id)
				if not now then return end
				now.set("title", title)
				now.set("text", text)
			end)
		end
		show_entry(nil)
	end
	local function words_field() return kept:field("words", { now_ms = o.now_ms, changed = asked_changed }) end
	local function show_pages(on, id)
		--: is(on, Boolean)
		--: is(id, Optional(String))
		pages, by = on, id or by
		noted:wrote("pages")
		if on then words_field():ask() end
	end
	local function found_pages()
		noted:read("pages")
		noted:read("asked")
		return store.find({ kind = "page", with_parts = true, conditions = property.typed(words_field():text()), links = by ~= ANYBODY and { shows = by } or nil, order = "title" })
	end
	local page_source = { count = function() return found_pages().count() end, key_at = function(i) return found_pages().key_at(i) end,
		index_of = function(id) return found_pages().index_of(id) end, name = function(id)
			local page = thing_of(id)
			return page and title_of(page) or ""
		end }
	--: is(page_source, controls.Source)
	local page_list = lists.new({ name = "Pages", source = page_source, asked = kept:asking():of(page_source), choice = kept:choice("pages"), open = function(ids)
		local id = ids[1]
		if not id then return end
		show_pages(false, nil)
		acts.turn_to(id)
	end })
	local entries = { count = function() return found_entries("").count() + 1 end, key_at = function(i) return i == 1 and ANYBODY or found_entries("").key_at(i - 1) end,
		index_of = function(id)
			if id == ANYBODY then return 1, true end
			local index, there = found_entries("").index_of(id)
			return index and index + 1, there
		end, name = function(id)
			local one = thing_of(id)
			return id == ANYBODY and "Anybody" or one and title_of(one) or ""
		end }
	--: is(entries, controls.Source)

	-- The scan ----------------------------------------------------------------------------------------------

	-- As text: for whom entries are being chosen.
	local function choosing_out()
		local now = choosing
		local area = now and now.area
		return { is_choosing = now ~= nil, mark = now and now.mark or "", chosen = now and table.concat(now.entries, " ") or "",
			area = area and ("%d %d %d %d"):format(area.x, area.y, area.w, area.h) or "" }
	end
	local function choosing_back()
		if was_open.flag("choosing") ~= true then return nil end
		local all, area = {}, nil
		--: is(all, List(String))
		--: is(area, Optional(planes.Area))
		for id in (was("chosen") or ""):gmatch("%S+") do all[#all + 1] = id end
		local x, y, w, h = (was("area") or ""):match("^(%d+) (%d+) (%d+) (%d+)$")
		if x and y and w and h then area = { x = tonumber(x) or 0, y = tonumber(y) or 0, w = tonumber(w) or 1, h = tonumber(h) or 1 } end
		return { mark = was("mark"), area = area, entries = all }
	end
	--: is_function(choosing_back, {}, { Optional(Choosing) })
	local function keep()
		local who = choosing_out()
		own:put_ui(was_open, kept:out(), { kind = "open", page = current and current.id or "", editing = editing or "", entry = entry or "", pages = pages, by = by, marks = is_marked,
			choosing = who.is_choosing, mark = who.mark, chosen = who.chosen, area = who.area }, nil)
	end

	local function let_go()
		local old = open
		open = nil
		if not old then return end
		if old.request then old.request:cancel() end
		if old.large then old.large:stop() end
		if old.picture then old.picture:close() end
	end
	-- Opens the picture of the page if it isn't open.
	local function show_scan()
		local page = page_now()
		local image = page and page.content("image")
		if not image or open and open.hash == image.hash then return end
		let_go()
		local new = { hash = image.hash, request = nil, picture = nil, large = nil, why = nil }
		--: is(new, Open)
		open = new
		new.request = o.open({ path = keeper.path_of(image), bytes = nil }, function(picture, why)
			new.request, new.picture, new.why = nil, picture, not picture and (why or "it can't be read") or nil
			if picture then
				new.large = larges.new(picture, kept:timers())
				local noted_at = page and own.program.thing(page.id)
				if noted_at then own:put(noted_at, { width = picture.width, height = picture.height }, nil) end
			end
			noted:wrote("scan")
		end)
		noted:wrote("scan")
	end
	function acts.turn_to(id)
		--: is(id, String)
		local page = store.thing(id) or current
		if current and id == current.id then return end
		if editing then finish(editing, "left") end
		if plane_name ~= "" then plane():leave() end
		let_go()
		current, plane_name = page, "scan " .. id
		choice:only({})
		noted:wrote("page")
		noted:wrote("scan")
		show_scan()
		plane():ask()
	end
	for i, path in ipairs(o.paths) do
		local page = store.named("scan of " .. path)
		if i == 1 or page.id == was("page") then current, plane_name = page, "scan " .. page.id end
		keeper.take_in(path, function(content, why)
			if not content then return wrong(why or path .. " can't be read") end
			local before = page.content("image")
			local function there()
				if current and page.id == current.id then show_scan() end
			end
			if before and before.hash == content.hash then return there() end
			own:change(store, { "Take in a scan" }, function()
				page.set("kind", "page")
				if not page.text("title") then page.set("title", path:match("[^/]*$") or path) end
				page.set_content("image", content)
			end, function(problem)
				if problem then wrong(problem) else there() end
			end)
		end)
	end
	if current and current.id == was("page") then
		editing, choosing = was("editing"), choosing_back()
	else choice:only({}) end
	show_scan()

	-- What there is to see -------------------------------------------------------------------------------------

	local function rule(name) return look[name] or error("there is no rule " .. name, 0) end
	--: is_function(rule, { String }, { looks.Rule })
	local KIND, WHAT, MORE, WHO_MARK, LINE_MARK = rule("kind"), rule("what"), rule("more"), rule("who_mark"), rule("line_mark")

	local function button(key, text, press, more)
		--: is(key, String)
		--: is(text, String)
		--: is(press, Function({}, {}))
		--: is(more, Optional(More))
		return { kind = "button", key = key, text = text, press = press, label = more and more.label, keys = more and more.keys, off = more and more.off, opens = more and more.opens,
			closes = more and more.closes }
	end
	--: is_function(button, { String, String, Function({}, {}), Optional(More) }, { things.Thing })
	local function group(key, children)
		--: is(key, String)
		--: is(children, List(things.Thing))
		return { kind = "group", key = key, look = look.actions, children = children }
	end
	--: is_function(group, { String, List(things.Thing) }, { things.Thing })

	-- What a program says of a line, if a person says something else.
	local function programs_words(line)
		--: is(line, stores.Thing)
		local own = line.text("text")
		for _, said in ipairs(line.said("text")) do
			local value = said.value
			if said.author.program ~= "" and type(value) == "string" and value ~= own then return value end
		end
		return nil
	end
	--: is_function(programs_words, { stores.Thing }, { Optional(String) })

	-- What can be done with a chosen one, in its row.
	local function more_of(part, is_line)
		--: is(part, stores.Thing)
		--: is(is_line, Boolean)
		local id, out = part.id, {}
		--: is(out, List(things.Thing))
		if is_line then
			local own = programs_words(part)
			if own then
				out[1] = { kind = "text", key = "program", look = KIND, text = "The program read: " .. own }
				out[2] = group("take", { button("use", "Use the program's words", function()
					change("Use the program's words", function()
						local now = thing_of(id)
						if now then now.unsay("text") end
					end)
					-- The button is gone then.
					list:ask()
				end) })
			end
			out[#out + 1] = group("do", { button("edit", "Correct", function() acts.edit(id) end), button("area", "Place", function() change_area(id) end, { label = "Change its place" }),
				button("earlier", "Earlier", function() move(id, -1) end), button("later", "Later", function() move(id, 1) end), button("delete", "Delete", function() acts.delete() end) })
		else
			local links = {}
			--: is(links, List(things.Thing))
			for i, one in ipairs(part.links("shows")) do links[i] = { kind = "link", key = one.id, text = title_of(one), to = "#entry/" .. one.id } end
			if #links > 0 then out[1] = group("entries", links) end
			out[#out + 1] = group("do", { button("who", "Who", function() list.o.open({ id }) end, { label = "Say who it is" }), button("area", "Place", function() change_area(id) end, { label = "Change its place" }),
				button("delete", "Delete", function() acts.delete() end) })
		end
		return { kind = "group", key = "open", look = look.open, children = out }
	end
	--: is_function(more_of, { stores.Thing, Boolean }, { things.Thing })

	local function row(id)
		--: is(id, String)
		noted:read("editing")
		local part = thing_of(id)
		if not part then return {} end
		local is_line, words = part.text("kind") == "line", ""
		if is_line then
			local number = 0
			for _, one in ipairs(parts()) do
				if one.is_line then number = number + 1 end
				if one.thing.id == id then break end
			end
			words = ("Line %d"):format(number)
		else words = "Character" end
		if not area_of(part) then words = words .. ", on the page as a whole" elseif is_older(part) then words = words .. ", marked on an older scan" end
		local cells = { { look = KIND, text = words }, { look = WHAT, text = name_of(part) } }
		--: is(cells, List(things.Cell))
		if editing == id then
			cells[2] = { look = WHAT, thing = { kind = "field", key = "text", label = words, field = typed(id), done = function(how) finish(id, how) end } }
		end
		-- With several, what is done is done to all of them, by the keys.
		if choice:has(id) and choice.count == 1 then cells[3] = { look = MORE, thing = more_of(part, is_line) } end
		return cells
	end
	--: is_function(row, { String }, { List(things.Cell) })

	local function marks_now()
		local marks = {}
		--: is(marks, List(planes.Mark))
		noted:read("marked")
		for _, part in ipairs(is_marked and parts() or {}) do
			local area = area_of(part.thing)
			if area and not is_older(part.thing) then
				marks[#marks + 1] = { key = part.thing.id, look = part.is_line and LINE_MARK or WHO_MARK, x = area.x, y = area.y, w = area.width, h = area.height }
			end
		end
		return marks
	end
	--: is_function(marks_now, {}, { List(planes.Mark) })

	local function read_it()
		local page, picture = page_now(), open and open.picture
		if not page or not picture then return end
		reader.read(keeper.for_program(reader.AUTHOR, page), page.id, picture.width, picture.height, wrong)
	end

	local FOUND = { { name = "Entry" } }
	--: is(FOUND, List(things.Column))
	local function who_source()
		noted:read("asked")
		return found_entries(clean(who_field():text()))
	end
	local entry_source = { count = function() return who_source().count() end, key_at = function(i) return who_source().key_at(i) end, index_of = function(id) return who_source().index_of(id) end,
		name = function(id) return entries.name(id) end }
	--: is(entry_source, controls.Source)
	local ENTRY = rule("title")
	local function who_row(id)
		--: is(id, String)
		noted:read("choosing")
		return { { look = ENTRY, thing = { kind = "check", key = "chosen", text = entries.name(id), checked = has_chosen(id) and "true" or "false", set = function(on) set_chosen(id, on) end } } }
	end
	--: is_function(who_row, { String }, { List(things.Cell) })
	local function page_row(id)
		--: is(id, String)
		return { { look = ENTRY, text = page_source.name(id) } }
	end
	--: is_function(page_row, { String }, { List(things.Cell) })

	local function dialogs()
		noted:read("choosing")
		noted:read("entry")
		noted:read("pages")
		local out, id = {}, entry
		--: is(out, List(things.Dialog))
		local who = choosing
		if who then
			noted:read("asked")
			local names = {}
			--: is(names, List(String))
			for i, one in ipairs(who.entries) do names[i] = entries.name(one) end
			out[1] = { kind = "dialog", key = "who", name = "Who is it?", open = true, close = leave_who, children = {
				{ kind = "field", key = "search", label = "Search, or a new name", field = who_field(), search = true, done = enter_who },
				{ kind = "text", key = "names", text = names[1] and "Chosen: " .. table.concat(names, ", ") or "Nobody is chosen", live = "status" },
				{ kind = "table", key = "found", look = look.found, row_look = look.entry, name = "Entries", columns = FOUND, source = entry_source, shows = who_field():text(), row = who_row },
				group("answers", { button("new", "New entry", new_entry, { off = clean(who_field():text()) == "" }), button("cancel", "Cancel", leave_who), button("done", "Done", done_who) }),
			} }
		end
		if id then
			out[#out + 1] = { kind = "dialog", key = "entry", name = "Entry", open = true, close = function() show_entry(nil) end, children = {
				{ kind = "field", key = "title", label = "Title", field = entry_title(id) },
				{ kind = "field", key = "text", label = "Text", field = entry_text(id) },
				group("answers", { button("pages", "Pages with it", function()
					keep_entry()
					show_pages(true, id)
				end), button("cancel", "Cancel", function() show_entry(nil) end), button("done", "Done", keep_entry) }),
			} }
		end
		if pages then
			noted:read("asked")
			out[#out + 1] = { kind = "dialog", key = "pages", name = "Pages", open = true, close = function() show_pages(false, nil) end, children = {
				{ kind = "field", key = "words", label = "What is said there, or its title", field = words_field(), search = true },
				{ kind = "one_of", key = "by", label = "Who is on it", source = entries, value = by, set = function(one)
					by = one
					noted:wrote("pages")
				end },
				{ kind = "table", key = "found", look = look.found, row_look = look.entry, name = "Pages", columns = { { name = "Page" } }, source = page_source, shows = by .. " " .. words_field():text(), row = page_row, list = page_list },
				group("answers", { button("close", "Close", function() show_pages(false, nil) end) }),
			} }
		end
		return out
	end
	--: is_function(dialogs, {}, { List(things.Dialog) })

	local function page()
		noted:read("page")
		noted:read("scan")
		noted:read("trouble")
		noted:read("marked")
		local its, now, back, forth = page_now(), open, doing.says()
		local picture, large, name = now and now.picture, now and now.large, its and its.text("title") or "Scans"
		if large then large.changes:read("") end
		local shows, gives = plane(), plane():gives()
		local off = not picture
		local words = trouble ~= "" and trouble or own:says() or now and now.why or picture and picture.problem or large and large.why or ""
		local actions = {
			group("view", {
				button("pages", "Pages", function() show_pages(true, ANYBODY) end, { keys = { "ctrl+f" }, opens = "pages" }),
				button("smaller", "−", function() shows:by(0.8) end, { label = "Smaller", off = off }), button("larger", "+", function() shows:by(1.25) end, { label = "Larger", off = off }),
				button("whole", "Whole", function() shows:fit("whole") end, { off = off }), button("wide", "Wide", function() shows:fit("wide") end, { off = off }),
				{ kind = "check", key = "marked", text = "Marks", checked = is_marked and "true" or "false", set = function(on)
					is_marked = on
					noted:wrote("marked")
				end },
				button("undo", "Undo", function() own:step(doing, false, wrong) end, { label = back and "Undo: " .. back, off = not back, keys = { "ctrl+z" } }),
				button("redo", "Redo", function() own:step(doing, true, wrong) end, { label = forth and "Redo: " .. forth, off = not forth, keys = { "ctrl+shift+z", "ctrl+y" } }),
			}),
			{ kind = "text", key = "status", look = trouble ~= "" and look.trouble or nil, text = words, live = "status" },
		}
		--: is(actions, List(things.Thing))
		local top = { { kind = "heading", key = "name", look = look.name, text = picture and ("%s, %d × %d, %d%%"):format(name, picture.width, picture.height, math.floor(shows:shows() * 100 + 0.5)) or name } }
		--: is(top, List(things.Thing))
		for _, one in ipairs(actions) do top[#top + 1] = one end
		-- As large as it was the last time, so that one is still at the same place of it when it comes; or as a page on paper, if it never came.
		local w, h = picture and picture.width or its and its.number("width") or 210, picture and picture.height or its and its.number("height") or 297
		local main = { kind = "plane", key = plane_name, label = name, w = w, h = h, picture = picture and "scan" or nil, plane = shows,
			marks = picture and marks_now() or {}, list = list }
		--: is(main, things.Thing)
		local new = gives and group("new", { button("keep", "Keep", function() shows:keep() end, { off = not shows:area() }), button("leave", "Cancel", function() shows:leave() end) })
			or group("new", { button("mark", "Mark a character", new_mark, { off = off }), button("line", "Mark a line", new_line, { off = off }),
				button("here", "Somebody on the page", function() acts.choose_who({ mark = nil, area = nil, entries = {} }) end, { off = off }),
				button("read", "Read", read_it, { label = "Have a program read what is said", off = off }) })
		local is_empty = on_page.count() == 0
		-- Not above the picture, which would move while something is drawn on it.
		local help = gives and "Draw it, or press on two of its corners. By keyboard: the arrows, then Shift with them, then Enter." or is_empty and "Nothing is marked here yet." or ""
		local beside = { new, { kind = "text", key = "help", look = look.kind, text = help, live = "status" } }
		--: is(beside, List(things.Thing))
		if not is_empty then
			beside[3] = { kind = "table", key = "parts", look = look.parts, row_look = look.part, name = "On this page", columns = { { name = "Kind" }, { name = "What" }, { name = "What can be done" } }, source = on_page, row = row, list = list, keys = { "delete" } }
		end
		return { title = name .. " - Scans", look = look, top = top, main = main, side = { kind = "group", key = "beside", look = look.beside, label = "On this page", children = beside }, dialogs = dialogs() }
	end
	--: is_function(page, {}, { things.Page })

	return { kept = kept, page = page, keep = keep, close = let_go, root = shown.new({ person = o.person, kept = kept, page = page, large = function(name) return name == "scan" and open and open.large or nil end,
		open = function(to)
			local id = to:match("^#entry/(.*)$")
			if id then show_entry(id) end
		end }) }
end
