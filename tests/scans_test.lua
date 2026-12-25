-- examples/scans.lua without a window (ui.trial), with a store in a folder of its own and a picture of tests/picture/.
local persons = require("ui.person")
local pictures = require("picture.picture")
local processes = require("locked.process")
local owns = require("example.own")
local trials = require("ui.trial")
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc
local process = require("linux.processes")(c)

local T = {}

local W, H = 1100, 800
local made = 0
local function random(n)
	made = made + 1
	return (("%016d"):format(made):rep(math.ceil(n / 16))):sub(1, n)
end

-- 900 by 700, larger than what stands there until a picture is known.
local function large_picture()
	local function number(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, 0) end
	local bytes = 900 * 700 * 3
	return "BM" .. number(54 + bytes) .. number(0) .. number(54) .. number(40) .. number(900) .. number(700) .. "\1\0\24\0" .. number(0) .. number(bytes) .. ("\0"):rep(16)
		.. ("\80\120\200"):rep(900 * 700)
end

local function children()
	local all = {}
	for id in (support.files.read_file(("/proc/%d/task/%d/children"):format(c.getpid(), c.getpid())) or ""):gmatch("%d+") do all[tonumber(id)] = true end
	return all
end

-- act(used): used: { t, keeper, store, program, again() }. again(): the program is started anew with the same store.
local function with_scans(names, act)
	local problems, directory = {}, support.directory()
	local function log(why) problems[#problems + 1] = why end
	local sockets, _, pair = support.connections(log)
	local idle, other_end = pair()
	local open_store = require("linux.stores")({ c = c, memory = memory, library = support.rows, architecture = support.architecture, root = support.root, socket = sockets, files = support.files,
		random = random, unix_time = process.unix_time, now_ms = support.now_ms, log = log })
	local started = {}
	local start = processes({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets,
		read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms, log = log })
	local its = pictures({ files = support.files, memory = memory, root = support.root, socket = sockets, now_ms = support.now_ms, start = function(work)
		local one, why = start(work)
		started[#started + 1] = one
		return one, why
	end })
	local paths, waits = {}, 0
	for i, name in ipairs(names) do
		paths[i] = directory.path .. "/" .. name
		assert(support.files.replace_file(paths[i], name == "large.bmp" and large_picture() or support.read(support.root .. "/tests/picture/" .. name)))
	end
	local function counting(request)
		waits = waits + 1
		local ended = false
		local function over() if not ended then ended, waits = true, waits - 1 end end
		local real = request(over)
		return { cancel = function()
			over()
			real:cancel()
		end }
	end
	local function open(from, done)
		return counting(function(over) return its.open(from, function(picture, why)
			over()
			if picture then
				local plain = picture.read
				function picture:read(options, shown) return counting(function(other) return plain(self, options, function(...) other() shown(...) end) end) end
			end
			done(picture, why)
		end) end)
	end
	local used = { paths = paths }
	-- The processes that help the store. They still have files there for a moment after it's closed.
	local helpers = {}
	local wakes = {}
	local function begin()
		local before = children()
		used.keeper = assert(open_store(directory.path .. "/things"))
		for id in pairs(children()) do if not before[id] then helpers[#helpers + 1] = id end end
		used.store = used.keeper.person
		used.own = owns.new({ keeper = used.keeper, name = "scans", now_ms = support.now_ms, wake = function(f, at) wakes[f] = at end, log = log, ui = support.ui_texts })
		local person, clock = persons.new(support.style(16).fonts, 1, false), { now = 0 }
		used.program = support.example("scans")({ person = person, keeper = used.keeper, own = used.own, paths = paths, now_ms = function() return clock.now end, open = open })
		local give_up = support.now_ms() + 60000
		used.t = trials.new({ person = person, glyphs = support.glyphs(), memory = memory, kept = used.program.kept, root = used.program.root, w = W, h = H, clock = clock, opens = true,
			came = function()
				if waits == 0 and used.keeper.taking() == 0 and used.keeper.waiting() == 0 then return false end
				assert(other_end.fd and support.now_ms() < give_up, ("nothing happens: %d %d %d"):format(waits, used.keeper.taking(), (used.keeper.waiting())))
				idle:recv(16, 20)
				return true
			end })
	end
	local function finish()
		used.program.keep()
		used.program.close()
		used.own:close()
		eq(used.keeper.close(), 0)
	end
	function used.again()
		finish()
		begin()
	end
	begin()
	local ok, why = xpcall(function() act(used) end, support.traceback)
	finish()
	for _, one in ipairs(started) do one:close() end
	local give_up = support.now_ms() + 30000
	for _, id in ipairs(helpers) do
		while c.kill(id, 0) do
			assert(support.now_ms() < give_up, "the store's process doesn't end")
			sockets.wait(20)
		end
	end
	directory.remove()
	if not ok then error(why, 0) end
	eq(table.concat(problems, "\n"), "")
end

local function page_of(used, i) return used.store.named("scan of " .. used.paths[i or 1]) end
-- What the rows say, one after the other.
local function rows(used)
	local out = {}
	local function texts(node, into)
		if node.el.kind == "text" and node.el.text ~= "" then into[#into + 1] = node.el.text end
		for _, child in ipairs(node.nodes) do texts(child, into) end
	end
	local function walk(node)
		if node.el.is and node.el.is.role == "row" then
			local into = {}
			texts(node, into)
			out[#out + 1] = table.concat(into, " | ", 1, math.min(2, #into))
			return
		end
		for _, child in ipairs(node.nodes) do walk(child) end
	end
	local grid = used.t:find("grid", "On this page")
	if grid then walk(grid) end
	return table.concat(out, "\n")
end
-- Where a place on the picture is in the window; x, y: from 0 to 1.
local function on_scan(used, x, y, i)
	local view = used.t:need("group", page_of(used, i).text("title"))
	local all = view.nodes[1]
	return view.sx + all.x + x * all.w, view.sy + all.y + y * all.h
end
local function draw(used, x, y, to_x, to_y, i)
	local from_x, from_y = on_scan(used, x, y, i)
	local x2, y2 = on_scan(used, to_x, to_y, i)
	used.t:drag(from_x, from_y, x2, y2)
end
local function kinds(page, kind)
	local out = {}
	for _, part in ipairs(page.parts()) do if part.text("kind") == kind then out[#out + 1] = part end end
	return out
end

function T.somebody_is_marked_and_shown_as_a_link()
	with_scans({ "four.jpg" }, function(used)
		local t = used.t
		local page = page_of(used)
		eq(page.text("title"), "four.jpg")
		t:press("button", "Larger") t:press("button", "Wide")
		t:press("button", "Mark a character")
		draw(used, 0.25, 0.25, 0.75, 0.5)
		-- The search has the keys at once, and Enter makes who isn't there yet.
		t:type("Mio") t:key("enter")
		-- The dialog has grown with what is in it.
		local dialog, done = t:need("dialog", "Who is it?"), t:need("button", "Done")
		assert(done.sy + done.h <= dialog.sy + dialog.h, "its buttons are cut off")
		t:type("Kai") t:key("enter")
		t:key("enter")
		local mark = assert(kinds(page, "mark")[1], "there is no mark")
		eq(mark.text("where"), "image#xywh=pixel:12,8,24,8")
		eq(mark.content("on").hash, page.content("image").hash)
		eq(#mark.links("shows"), 2)
		eq(rows(used), "Character | Mio, Kai")
		-- The row of a mark that is pressed on the picture has its entries.
		t:press("button", "Somebody on the page")
		t:type("mi") t:key("enter") t:key("enter")
		eq(#kinds(page, "mark"), 2)
		assert(rows(used):find("Character, on the page as a whole | Mio", 1, true), rows(used))
		eq(#used.store.find({ kind = "entry" }).ids(), 2)
		t:press_at(on_scan(used, 0.5, 0.35))
		t:press("link", "Kai")
		t:type("Her brother.")
		t:press("button", "Done")
		eq(used.store.find({ kind = "entry", words = "brother" }).count(), 1)
		-- Taken back one by one.
		t:key("z", "ctrl")
		eq(used.store.find({ kind = "entry", words = "brother" }).count(), 0)
	end)
end

function T.what_is_open_is_there_after_a_restart()
	with_scans({ "alpha.png", "large.bmp" }, function(used)
		local t = used.t
		t:press("button", "Pages")
		t:double("row", "large.bmp")
		t:press("button", "Larger") t:press("button", "Larger")
		local view = t:need("group", "large.bmp")
		t:drag(view.sx + 200, view.sy + 200, view.sx + 150, view.sy + 160)
		local function place()
			local node = used.t:need("group", "large.bmp")
			local all = node.nodes[1]
			return ("%.2f %.2f %.2f"):format(all.x, all.y, all.w)
		end
		local where = place()
		assert(tonumber(where:match("^%S+")) < 0, where)
		-- Also after another page was there.
		t:press("button", "Pages") t:double("row", "alpha.png")
		t:press("button", "Pages") t:double("row", "large.bmp")
		eq(place(), where)
		-- While somebody is being named.
		t:press("button", "Mark a character")
		draw(used, 0.25, 0.25, 0.75, 0.5, 2)
		t:type("Mio") t:key("enter") t:type("Ka")
		used.again() t = used.t
		eq(place(), where)
		t:type("i") t:key("enter") t:key("enter")
		eq(rows(used), "Character | Mio, Kai")
		-- While an entry is being written.
		t:press("row", "Mio, Kai")
		t:press("link", "Kai")
		t:type("Her cou")
		used.again() t = used.t
		eq(used.store.find({ kind = "entry", words = "cou" }).count(), 0, "only what is done is an entry")
		t:type("sin.") t:press("button", "Done")
		eq(used.store.find({ kind = "entry", words = "cousin" }).count(), 1)
		used.again() t = used.t
		t:press("button", "Undo: Write an entry")
		eq(used.store.find({ kind = "entry", words = "cousin" }).count(), 0)
		-- While a line is being corrected, with the marks off.
		t:press("button", "Have a program read what is said")
		t:press("checkbox", "Marks")
		t:double("row", "待って!")
		t:type("!")
		used.again() t = used.t
		t:type("!") t:key("enter")
		assert(rows(used):find("待って!!!", 1, true), rows(used))
		t:press_at(on_scan(used, 0.5, 0.35, 2))
		eq(used.program.kept:choice("parts").count, 1, "a press on the picture chooses nothing without marks")
		eq(#kinds(page_of(used, 2), "mark"), 1)
		eq(place(), where)
	end)
end

function T.what_is_read_is_corrected()
	with_scans({ "four.jpg" }, function(used)
		local t, page = used.t, page_of(used)
		local function read() t:press("button", "Have a program read what is said") end
		read()
		eq(rows(used), "Line 1 | 日寺間がない!\nLine 2 | どこへ行くの?\nLine 3 | すぐに戻る。\nLine 4 | 待って!")
		-- By keyboard, from line to line.
		t:double("row", "日寺間がない!")
		t:key("a", "ctrl")
		t:type("時間がない!")
		t:key("enter")
		t:type("?")
		t:key("escape")
		eq(rows(used):match("^[^\n]*\n[^\n]*"), "Line 1 | 時間がない!\nLine 2 | どこへ行くの?")
		-- The other half is still said, and stays when it's read again.
		read()
		eq(rows(used):match("^[^\n]*"), "Line 1 | 時間がない!")
		eq(#kinds(page, "line"), 4)
		t:press("row", "時間がない!")
		t:press("button", "Later")
		eq(rows(used), "Line 1 | どこへ行くの?\nLine 2 | 時間がない!\nLine 3 | すぐに戻る。\nLine 4 | 待って!")
		read()
		eq(rows(used):match("^[^\n]*"), "Line 1 | どこへ行くの?")
		t:press("button", "Use the program's words")
		eq(rows(used):match("\n([^\n]*)"), "Line 2 | 日寺間がない!")
		t:key("delete")
		eq(#kinds(page, "line"), 3)
		read()
		eq(#kinds(page, "line"), 3)
	end)
end

function T.a_line_is_drawn_by_keyboard()
	with_scans({ "four.jpg" }, function(used)
		local t, page = used.t, page_of(used)
		t:press("button", "Mark a line")
		t:key("right") t:key("right", "shift")
		t:key("enter")
		t:type("Hello")
		t:key("enter")
		local line = assert(kinds(page, "line")[1], "there is no line")
		eq(line.text("text"), "Hello")
		-- A third of what is there, and then wider by 8, which is as far as an arrow goes at this size.
		eq(line.text("where"), "image#xywh=pixel:16,11,24,10")
		local before = line.text("where")
		t:press("button", "Change its place")
		t:key("left")
		t:key("escape")
		eq(line.text("where"), before)
		t:press("button", "Change its place")
		t:key("left")
		t:press("button", "Keep")
		assert(line.text("where") ~= before, "it didn't move")
		-- Without marks there is only the picture, and the row is still there.
		t:press("checkbox", "Marks")
		t:press("row", "Hello")
	end)
end

function T.pages_are_found_by_what_is_on_them()
	with_scans({ "four.jpg", "alpha.png" }, function(used)
		local t = used.t
		t:press("button", "Somebody on the page")
		t:type("Mio") t:key("enter") t:key("enter")
		t:press("button", "Have a program read what is said")
		local function found()
			local ids, out = t:need("grid", "Pages").nodes, {}
			local function walk(node)
				if node.el.is and node.el.is.role == "row" then out[#out + 1] = node.el.is.name end
				for _, child in ipairs(node.nodes) do walk(child) end
			end
			for _, node in ipairs(ids) do walk(node) end
			return table.concat(out, " ")
		end
		t:key("f", "ctrl")
		eq(found(), "alpha.png four.jpg")
		t:type("戻る")
		eq(found(), "four.jpg")
		t:key("a", "ctrl") t:type("nothing like that")
		eq(found(), "")
		t:key("escape")
		t:press("row", "Mio")
		t:press("link", "Mio")
		t:press("button", "Pages with it")
		t:key("a", "ctrl") t:key("delete")
		eq(found(), "four.jpg")
		t:press("button", "Close")
		t:press("button", "Pages")
		eq(found(), "alpha.png four.jpg")
		t:double("row", "alpha.png")
		eq(rows(used), "")
		assert(t:need("group", "alpha.png"))
	end)
end

function T.another_scan_of_the_page()
	with_scans({ "four.jpg" }, function(used)
		used.t:press("button", "Have a program read what is said")
		local page = page_of(used)
		local id, hash = page.id, page.content("image").hash
		assert(support.files.replace_file(used.paths[1], support.read(support.root .. "/tests/picture/alpha.png")))
		used.again()
		page = page_of(used)
		eq(page.id, id)
		assert(page.content("image").hash ~= hash, "it still has the old one")
		eq(rows(used):match("^[^\n]*"), "Line 1, marked on an older scan | 日寺間がない!")
		-- None of them is on the picture: a press there chooses nothing.
		used.t:press_at(on_scan(used, 0.85, 0.15))
		eq(used.program.kept:choice("parts").count, 0)
	end)
end

function T.a_picture_that_is_gone_is_still_there()
	with_scans({ "four.jpg" }, function(used)
		support.remove(used.paths[1])
		used.again()
		eq(page_of(used).text("title"), "four.jpg")
		assert(used.t:need("status", "there is no file " .. used.paths[1]))
		assert(used.t:need("heading", "four.jpg, 48 × 32, 100%"))
	end)
end

return T
