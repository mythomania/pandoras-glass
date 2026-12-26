-- All notes of one notebook into another one, whatever keeps them, with what would be lost said before anything is written.
--
--   moving.plan(from, to, told): reads all notes, writes nothing, and tells the Plan. Its running tells how far it is, in "pages"
--   Plan: count_notes, count_files: what would be moved. losses: LossOfNote: title: of the note there was, and what it would lose
--     move(told): the notebooks.Changed: all of them or none, and its `undo` takes them away again. What was read for the plan is what is moved. The old notes stay, whatever happens.
--       Files that notes show go first, one by one, and stay if the rest fails or is undone, as a Notebook can't take one away
-- A note gets another title if it can't have its own there; that's told as a loss. Whether something is lost is seen by reading what would be written, so it also counts what nobody thought of here.
local comparing = require("documents.comparing")
local documents = require("documents.document")
local notebooks = require("notes.notebook")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Block = documents.Block
--: local TextBlock = documents.TextBlock
--: local Mark = documents.Mark
--: local Note = notebooks.Note
--: local Page = notebooks.Page
--: local Notebook = notebooks.Notebook
--: local NewNote = notebooks.NewNote
--: LossOfNote = { title = results.Content(String), loss = results.Loss }
--: Plan = { count_notes = Number, count_files = Number, losses = List(LossOfNote), move = Function({ results.Told(notebooks.Changed) }, { results.Running }) }
-- number: of a text in the blocks.
--: LinkThere = { number = Number, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = notebooks.Target, spot = Optional(notebooks.Spot) }
--: Moving = { page = Page, new = NewNote, links = List(LinkThere), is_out = Boolean }
--: Showing = { of = Moving, link = LinkThere, file = Number }

local TRIES = 9

-- The same blocks without these marks.
local function copied(blocks, without)
	--: is(blocks, List(Block)); is(without, Set(Mark))
	local copy = nil
	--: is(copy, Optional(Function({ List(Block) }, { List(Block) })))
	local function inner(list) return copy and copy(list) or {} end
	--: is_function(inner, { List(Block) }, { List(Block) })
	local function marks_of(block)
		--: is(block, TextBlock)
		local all = {}
		--: is(all, List(Mark))
		for _, mark in ipairs(block.marks) do if not without[mark] then all[#all + 1] = mark end end
		return all
	end
	--: is_function(marks_of, { TextBlock }, { List(Mark) })
	copy = function(list)
		local all = {}
		--: is(all, List(Block))
		for i, block in ipairs(list) do
			if block.is == "paragraph" then all[i] = { is = "paragraph", text = block.text, marks = marks_of(block) }
			elseif block.is == "heading" then all[i] = { is = "heading", text = block.text, marks = marks_of(block), level = block.level, name = block.name }
			elseif block.is == "code" then all[i] = { is = "code", text = block.text, marks = marks_of(block), language = block.language }
			elseif block.is == "list" then
				local items = {}
				--: is(items, List(documents.Item))
				for k, item in ipairs(block.items) do items[k] = { blocks = inner(item.blocks), is_checked = item.is_checked } end
				all[i] = { is = "list", items = items, is_numbered = block.is_numbered, first_number = block.first_number }
			elseif block.is == "quote" then all[i] = { is = "quote", blocks = inner(block.blocks) }
			elseif block.is == "group" then all[i] = { is = "group", what = block.what, blocks = inner(block.blocks) }
			elseif block.is == "table" then
				local rows = {}
				--: is(rows, List(List(documents.Cell)))
				for k, row in ipairs(block.rows) do
					local cells = {}
					--: is(cells, List(documents.Cell))
					for m, cell in ipairs(row) do cells[m] = { blocks = inner(cell.blocks), is_heading = cell.is_heading, columns = cell.columns, rows = cell.rows } end
					rows[k] = cells
				end
				all[i] = { is = "table", rows = rows }
			else all[i] = block end
		end
		return all
	end
	return copy(blocks)
end
--: is_function(copied, { List(Block), Set(Mark) }, { List(Block) })

local function number_of(blocks, wanted)
	--: is(blocks, List(Block)); is(wanted, Optional(Block))
	for i, one in ipairs(documents.texts(blocks)) do if one == wanted then return i end end
	return nil
end
--: is_function(number_of, { List(Block), Optional(Block) }, { Optional(Number) })

local function said(one)
	--: is(one, property.Property)
	if one.is == "text" then return one.text elseif one.is == "number" then return tostring(one.number) elseif one.is == "time" then return tostring(one.unix_seconds) else return tostring(one.is_so) end
end
--: is_function(said, { property.Property }, { String })

function M.plan(from, to, told)
	--: is(from, Notebook); is(to, Notebook); is(told, results.Told(Plan))
	local steps = results.steps_with_progress()
	local all, losses, showing, files = {}, {}, {}, {}
	--: is(all, List(Moving)); is(losses, List(LossOfNote)); is(showing, List(Showing)); is(files, List(notebooks.AttachedFile))
	local function lose(title, what, why, content) losses[#losses + 1] = { title = title, loss = { what = what, content = content, why = why } } end
	--: is_function(lose, { String, String, String, Optional(String) }, {})
	local function pass(result)
		--: is(result, results.Trouble)
		told(result)
	end
	--: is_function(pass, { results.Trouble }, {})
	-- What `to` says to this: next_(pages), or no(why).
	local function ask(edits, no, next_)
		--: is(edits, List(NewNote)); is(no, Function({ String }, {})); is(next_, Function({ notebooks.Foreseen }, {}))
		local own = {}
		--: is(own, List(notebooks.Edit))
		for i, one in ipairs(edits) do own[i] = one end
		if steps.is_stopped() then return told({ is = "stopped" }) end
		steps.now(to.foresee(own, function(result)
			if result.is == "done" then next_(result.value) elseif result.is == "failed" then no(result.why) else pass(result) end
		end))
	end
	--: is_function(ask, { List(NewNote), Function({ String }, {}), Function({ notebooks.Foreseen }, {}) }, {})

	local function finish(foreseen, notes)
		--: is(foreseen, notebooks.Foreseen); is(notes, List(NewNote))
		local at, known = 0, {}
		--: is(known, Set(String))
		for _, own in ipairs(all) do
			if own.is_out then continue end
			at = at + 1
			local now, was, title = foreseen.pages[at], own.page, own.page.note.title
			if not now then continue end
			for _, loss in ipairs(comparing.lost(own.new.blocks, now.document.blocks)) do
				losses[#losses + 1] = { title = title, loss = loss }
				known[loss.content or ""] = true
			end
			local there = {}
			--: is(there, Map(String, Number))
			for _, one in ipairs(now.note.properties) do
				local key = one.name .. "\0" .. said(one)
				there[key] = (there[key] or 0) + 1
			end
			for _, one in ipairs(own.new.properties) do
				local key = one.name .. "\0" .. said(one)
				if not there[key] then lose(title, "the property " .. one.name, "it would be read as something else", said(one)) end
			end
			-- What a part is called so that links find it is made anew.
			for _, saying in ipairs(was.sayings) do for _, one in ipairs(saying.properties) do
				if one.name:lower() ~= "id" and one.name ~= "CUSTOM_ID" then lose(title, "a property of a part of it", "these properties aren't moved", one.name .. ": " .. said(one)) end
			end end
			for i, one in ipairs(was.tasks) do
				local new = now.tasks[i]
				if not new then lose(title, "that something is a task", "text in this form isn't a task there", one.task.title)
				else
					if one.task.due and not new.task.due then lose(title, "when a task is due", "it has a different format there, and would only be text", one.task.title) end
					if one.task.priority and not new.task.priority then lose(title, "the priority of a task", "it has a different format there, and would only be text", one.task.title) end
					if one.task.comes_back and not new.task.comes_back then lose(title, "the repetition of a task", "it has a different format there, and would only be text", one.task.title) end
				end
			end
		end
		-- Of these it isn't said in which note, and most of them were seen already.
		for _, loss in ipairs(foreseen.losses) do if not loss.content or not known[loss.content] then losses[#losses + 1] = { title = "", loss = loss } end end
		local plan = { count_notes = #notes, count_files = #files, losses = losses, move = function(told_)
			--: is(told_, results.Told(notebooks.Changed))
			local own, added = results.steps_with_progress(), {}
			--: is(added, List(notebooks.AttachedFile))
			local function write()
				for _, one in ipairs(showing) do
					local file, block = added[one.file], documents.texts(one.of.new.blocks)[one.link.number]
					local links = one.of.new.links or {}
					if file and block then
						local shown = { block = block, from_byte = one.link.from_byte, to_byte = one.link.to_byte, is_embedded = one.link.is_embedded, to = { is = "file", file = file } } --: is(shown, notebooks.NewNoteLink)
						links[#links + 1] = shown
					end
					one.of.new.links = links
				end
				showing = {}
				local edits = {}
				--: is(edits, List(notebooks.Edit))
				for i, one in ipairs(notes) do edits[i] = one end
				own.now(to.change(edits, told_))
			end
			--: is_function(write, {}, {})
			local function go_on()
				local file, add = files[#added + 1], to.add_file
				if own.is_stopped() then return told_({ is = "stopped" }) end
				if not file or not add then return write() end
				own.tell_progress({ done = #added, total = #files, unit = "files" })
				own.now(file.read(function(content)
					if content.is ~= "done" then return told_(content) end
					own.now(add({ name = file.name, content = content.value }, function(result)
						if result.is ~= "done" then return told_(result) end
						added[#added + 1] = result.value
						go_on()
					end))
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
			return own.running
		end } --: is(plan, Plan)
		told(results.done(plan))
	end
	--: is_function(finish, { notebooks.Foreseen, List(NewNote) }, {})

	-- Once each note is known to be possible there: what leads from one to the other.
	local function link_all()
		local notes, moving = {}, {}
		--: is(notes, List(NewNote)); is(moving, Map(String, Moving))
		for _, own in ipairs(all) do if not own.is_out then moving[own.page.note.key] = own end end
		for _, own in ipairs(all) do
			if own.is_out then continue end
			notes[#notes + 1] = own.new
			local texts = documents.texts(own.new.blocks)
			local links = {}
			--: is(links, List(notebooks.NewNoteLink))
			for _, one in ipairs(own.links) do
				local block, target, title = texts[one.number], one.to, own.page.note.title
				if not block then continue end
				local name = block.text:sub(one.from_byte + 1, one.to_byte)
				if target.is == "nothing yet" then links[#links + 1] = { block = block, from_byte = one.from_byte, to_byte = one.to_byte, is_embedded = one.is_embedded, to = { is = "nothing yet", title = target.title } }
				elseif target.is == "file" then
					local number = nil
					--: is(number, Optional(Number))
					for i, file in ipairs(files) do if file.is_same_as(target.file) then number = i end end
					if not to.add_file then lose(title, "a file that it shows", "there are no files there", target.file.name)
					else
						if not number then files[#files + 1] = target.file end
						local shows = { of = own, link = one, file = number or #files } --: is(shows, Showing)
						showing[#showing + 1] = shows
					end
				elseif target.is == "note" then
					local spot, goal = one.spot, nil
					--: is(goal, Optional(Moving))
					if spot then goal = moving[spot.page.note.key] end
					if not spot or not goal then lose(title, "a link", "its target isn't moved", name)
					else
						local at = spot.block and number_of(spot.page.document.blocks, spot.block)
						if (spot.block or spot.is_part_lost) and not at then lose(title, "the part that a link points to", "it can't be found", name) end
						links[#links + 1] = { block = block, from_byte = one.from_byte, to_byte = one.to_byte, is_embedded = one.is_embedded, to = { is = "new note", note = goal.new, block = at and documents.texts(goal.new.blocks)[at] } }
					end
				elseif target.is == "unknown" then lose(title, "a link", target.why, name)
				else continue end
			end
			own.new.links = links
		end
		if #notes == 0 then return finish({ pages = {}, count_others = 0, losses = {} }, notes) end
		local function no(why)
			--: is(why, String)
			told(results.failed("they can't all be moved: " .. why))
		end
		ask(notes, no, function(foreseen) finish(foreseen, notes) end)
	end
	--: is_function(link_all, {}, {})

	-- Makes of a note one that there can be; tells what that costs.
	local taken = {}
	--: is(taken, Map(String, NewNote))
	local function fit(own, next_)
		--: is(own, Moving); is(next_, Function({}, {}))
		local new, title = own.new, own.page.note.title
		local function give_up(why)
			--: is(why, String)
			own.is_out = true
			lose(title, "all of the note", why, nil)
			next_()
		end
		--: is_function(give_up, { String }, {})
		-- with: those before that are called the same.
		local function try(count, why_not)
			--: is(count, Number); is(why_not, String)
			if count > TRIES then return give_up(why_not) end
			local wanted = new.title or ""
			local edits = { new }
			--: is(edits, List(NewNote))
			local other = taken[wanted:lower()]
			if other then edits[2] = other end
			ask(edits, function(why)
				local plain = (title:gsub("[/\\:%*%?\"<>|#%^%[%]%c]", "-"):gsub("^[%s%.]+", ""):gsub("[%s%.]+$", ""))
				if plain == "" then plain = "Untitled" end
				new.day = nil
				new.title = count > 1 and plain .. " " .. count or plain
				if new.title == wanted and count == 1 then new.title = plain .. " 2" return try(3, why) end
				try(count + 1, why)
			end, function()
				if new.title and new.title ~= title then lose(title, "its title", "it can't have that title there, and is now called " .. new.title, nil) end
				if new.title then taken[new.title:lower()] = new end
				next_()
			end)
		end
		--: is_function(try, { Number, String }, {})
		-- One property after the other, on a note without anything else.
		local kept, at = {}, 0
		--: is(kept, List(property.Property))
		local function go_on()
			at = at + 1
			local one = own.page.note.properties[at]
			if not one then
				new.properties = kept
				return try(1, "")
			end
			local tried = {}
			--: is(tried, List(property.Property))
			for i, each in ipairs(kept) do tried[i] = each end
			tried[#tried + 1] = one
			-- Nobody has a note that is called so.
			local probe = { is = "new note", title = "f00dfeed", blocks = {}, properties = tried } --: is(probe, NewNote)
			ask({ probe }, function(why)
				lose(title, "the property " .. one.name, why, said(one))
				go_on()
			end, function()
				kept = tried
				go_on()
			end)
		end
		--: is_function(go_on, {}, {})
		if #own.page.note.properties == 0 then return try(1, "") end
		-- Mostly all of them can be.
		local probe = { is = "new note", title = "f00dfeed", blocks = {}, properties = own.page.note.properties } --: is(probe, NewNote)
		ask({ probe }, function() go_on() end, function()
			new.properties = own.page.note.properties
			try(1, "")
		end)
	end
	--: is_function(fit, { Moving, Function({}, {}) }, {})
	local function fit_all(at)
		--: is(at, Number)
		local own = all[at]
		if own then fit(own, function() fit_all(at + 1) end) else link_all() end
	end
	--: is_function(fit_all, { Number }, {})

	local function take(page, next_)
		--: is(page, Page); is(next_, Function({}, {}))
		local links, without = {}, {}
		--: is(links, List(LinkThere)); is(without, Set(Mark))
		local note = page.note
		for _, link in ipairs(page.links) do
			local block, to_ = link.block, link.to
			if to_.is == "address" then continue end
			local number = block and number_of(page.document.blocks, block)
			if not block or not number then
				if to_.is == "note" or to_.is == "file" then lose(note.title, "a link", "it's in the property " .. (link.property_name or "") .. ", where it would only be text", nil) else continue end
				continue
			end
			for _, mark in ipairs(block.marks) do
				local is_one = mark.is == "link" or mark.is == "picture" or mark.is == "embedded"
				if is_one and mark.from_byte == link.from_byte and mark.to_byte == link.to_byte then without[mark] = true end
			end
			links[#links + 1] = { number = number, from_byte = link.from_byte, to_byte = link.to_byte, is_embedded = link.is_embedded, to = to_, spot = nil }
		end
		local board = page.board
		local own = { page = page, links = links, is_out = false, new = { is = "new note", title = note.title, day = nil, blocks = board and {} or copied(page.document.blocks, without), properties = {}, board = board, links = {} } } --: is(own, Moving)
		if note.day and to.note_of_day then own.new.day, own.new.title = note.day, nil end
		if board then own.links = {} end
		all[#all + 1] = own
		local at = 0
		local function go_on()
			at = at + 1
			local link = own.links[at]
			if not link then return next_() end
			local target = link.to
			if target.is ~= "note" then return go_on() end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			steps.now(target.open(function(spot)
				if spot.is == "done" then link.spot = spot.value elseif spot.is == "failed" then link.spot = nil else return pass(spot) end
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end
	--: is_function(take, { Page, Function({}, {}) }, {})

	steps.now(results.list_all(function(hear) return from.find({}, hear) end, function(listed)
		--: is(listed, results.Result(List(Note)))
		if listed.is ~= "done" then return told(listed) end
		local at = 0
		local function go_on()
			at = at + 1
			local note = listed.value[at]
			if not note then return fit_all(1) end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			steps.tell_progress({ done = at - 1, total = #listed.value, unit = "pages" })
			steps.now(note.read(function(page)
				if page.is == "done" then take(page.value, go_on)
				-- It was removed meanwhile.
				elseif page.is == "failed" then go_on()
				else told(page) end
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
	return steps.running
end
--: is_function(M.plan, { Notebook, Notebook, results.Told(Plan) }, { results.Running })

return M
