-- terminals.screen and what it's made of: what is seen, kept and answered, and what a stranger's output can't get done.
local support = ...
local eq = support.eq
local screens = require("terminals.screen")

local T = {}

local function new(columns, rows, more)
	local own = { answers = {}, events = {} }
	local options = { columns = columns or 20, rows = rows or 5, history_bytes = 1000000, answer = function(bytes) own.answers[#own.answers + 1] = bytes end,
		tell = function(event) own.events[#own.events + 1] = event end }
	for key, value in pairs(more or {}) do options[key] = value end
	own.screen = screens.new(options)
	function own.write(...) for _, one in ipairs({ ... }) do own.screen:write(one) end end
	function own.text()
		local list = {}
		for i, row in ipairs(own.screen:rows()) do list[i] = table.concat(row.text, "", 1, row.used) end
		while list[#list] == "" do list[#list] = nil end
		return table.concat(list, "\n")
	end
	function own.history()
		local list, history = {}, own.screen.history
		for number = history.first, history.last do
			local parts = {}
			for _, one in ipairs(history:get(number).stretches) do parts[#parts + 1] = one.text end
			list[#list + 1] = table.concat(parts)
		end
		return table.concat(list, "\n")
	end
	function own.asked(bytes)
		own.answers = {}
		own.screen:write(bytes)
		return table.concat(own.answers)
	end
	return own
end

function T.text_goes_on_in_the_next_row()
	local own = new(5, 3)
	own.write("abcdefg\r\nx")
	eq(own.text(), "abcde\nfg\nx")
	eq(own.screen:rows()[1].goes_on, true)
	eq(own.screen:rows()[2].goes_on, false)
end

function T.wide_letters_take_two_cells()
	local own = new(5, 3)
	own.write("ab漢字")
	eq(own.text(), "ab漢\n字", "one that doesn't fit isn't cut")
	own.write("\27[1;4Hx")
	eq(own.text(), "ab x\n字", "half of one is none")
end

function T.several_code_points_are_one_letter()
	local own = new(20, 3)
	own.write("👩‍👩‍👧|e\204\129|❤\239\184\143|🇩🇪|")
	local row = own.screen:rows()[1]
	eq(row.text[1], "👩‍👩‍👧")
	eq(row.text[3], "|")
	eq(row.text[4], "e\204\129")
	eq(row.text[6], "❤\239\184\143")
	eq(row.text[8], "|")
	eq(row.text[9], "🇩🇪")
	eq(row.text[11], "|")
	own.write("\27[?2027l\r\n👩‍👩")
	eq(own.screen:rows()[2].text[3], "👩", "without the mode, each takes its own cells, as for programs that count that way")
end

-- Whole letters come out of bytes that arrive one by one, and so do sequences.
function T.it_does_not_matter_where_what_arrives_is_cut()
	local pieces = { "abc", "漢字", "👩‍👩‍👧", "\27[31m", "\27[2;3H", "\27]0;a title\7", "\r\n", "\27[K", "\27[2J", "\27[38;2;1;2;3m", "e\204\129", "\27]8;;https://a.example/\27\\x\27]8;;\27\\", "\27P$qm\27\\", "\255\128",
		"\27[?1049h", "\27[?1049l", "\27[5;1H\n", "\27[2;4r", "\27M", "\27[3@", "\27[2P", "\27(0qqx\27(B", "\t", "\8", "\27[4h", "\27[4l", "\27[3b" }
	local random = support.random and support.random(7) or nil
	local seed = 7
	local function pick(n)
		if random then return random(n) end
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n + 1
	end
	for _ = 1, 60 do
		local all = {}
		for i = 1, 60 do all[i] = pieces[pick(#pieces)] end
		local bytes = table.concat(all)
		local whole, cut = new(), new()
		whole.write(bytes)
		local at = 1
		while at <= #bytes do
			local n = pick(7)
			cut.write(bytes:sub(at, at + n - 1))
			at = at + n
		end
		eq(cut.text(), whole.text())
		eq(cut.history(), whole.history())
		eq(table.concat(cut.answers), table.concat(whole.answers))
		eq(cut.screen.x .. "," .. cut.screen.y, whole.screen.x .. "," .. whole.screen.y)
	end
end

-- Whatever bytes come: no error, and a screen that is one.
function T.any_bytes_leave_a_whole_screen()
	local seed = 99
	local function pick(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n + 1
	end
	local starts = { "\27[", "\27]", "\27P", "\27_G", "\27", "", "\27[?", "\27[>", "\27(", "\27#" }
	local finals = "@ABCDEFGHIJKLMPSTXZ`abcdefghlmnpqrstuvwxyz{|}~"
	for _ = 1, 200 do
		local own = new(3 + pick(20), 1 + pick(6))
		for _ = 1, 80 do
			local kind = pick(6)
			if kind <= 3 then
				local parts = { starts[pick(#starts)] }
				for _ = 1, pick(4) - 1 do parts[#parts + 1] = (pick(5) == 1 and "99999999999" or tostring(pick(30) - 1)) .. (pick(6) == 1 and ":" or ";") end
				if pick(4) == 1 then parts[#parts + 1] = (" $'*\"#!"):sub(pick(7), -1):sub(1, 1) end
				local at = pick(#finals)
				own.write(table.concat(parts) .. finals:sub(at, at))
			elseif kind == 4 then
				local bytes = {}
				for i = 1, pick(20) do bytes[i] = string.char(pick(256) - 1) end
				own.write(table.concat(bytes))
			elseif kind == 5 then own.write(({ "漢字漢字", "e\204\129", "👩‍👩‍👧", "\239\184\143", "abc\r\n" })[pick(5)])
			elseif pick(4) == 1 then own.screen:resize(1 + pick(30), pick(9), 8, 16) end
			local screen = own.screen
			assert(#screen:rows() == screen.count, "rows")
			assert(screen.x >= 1 and screen.x <= screen.columns and screen.y >= 1 and screen.y <= screen.count, "cursor")
			for _, row in ipairs(screen:rows()) do
				assert(#row.text == screen.columns and #row.styles == screen.columns, "columns: " .. #row.text .. " of " .. screen.columns)
				assert(row.text[1] ~= "", "half a letter at the beginning")
				for column = 2, screen.columns do assert(row.text[column] ~= "" or row.text[column - 1] ~= "", "two halves") end
				assert(row.used <= screen.columns)
			end
		end
	end
end

function T.what_scrolled_away_is_lines_and_not_rows()
	local own = new(5, 2)
	own.write("abcdefgh\r\n1\r\n2\r\n3")
	eq(own.history(), "abcdefgh\n1")
	eq(own.text(), "2\n3")
end

function T.another_width_breaks_lines_anew_and_back()
	local own = new(20, 4)
	own.write("one two three four five six\r\n\27[1mbold\27[m\r\n漢字漢字漢字漢字\r\n$ ls")
	local before, history = own.text(), own.history()
	own.screen:resize(7, 4, 8, 16)
	eq(own.text(), "漢字漢\n字漢字\n漢字\n$ ls")
	own.write("x")
	eq(own.text(), "漢字漢\n字漢字\n漢字\n$ lsx", "the cursor stays where it was in the text")
	own.write("\8\27[K")
	own.screen:resize(20, 4, 8, 16)
	eq(own.text(), before)
	eq(own.history(), history)
	own.screen:resize(20, 2, 8, 16)
	eq(own.text(), "漢字漢字漢字漢字\n$ ls")
	own.screen:resize(20, 4, 8, 16)
	eq(own.text(), before)
end

function T.the_other_screen_keeps_nothing_and_leaves_no_trace()
	local own = new(10, 3)
	own.write("before\r\n", "\27[?1049h", "a\r\nb\r\nc\r\nd\r\ne")
	eq(own.text(), "c\nd\ne")
	eq(own.history(), "")
	own.write("\27[?1049l", "after")
	eq(own.text(), "before\nafter")
end

function T.what_is_cleared_can_still_be_read_unless_that_is_cleared()
	local own = new(10, 3)
	own.write("secret\r\nx\27[H\27[2J")
	eq(own.text(), "")
	eq(own.history(), "secret\nx")
	own.write("\27[3J")
	eq(own.history(), "")
end

function T.a_line_without_an_end_is_no_trouble()
	local own = new(80, 5)
	own.write(("x"):rep(500000))
	assert(own.screen.history.last - own.screen.history.first < 10)
	own.screen:resize(40, 5, 8, 16)
	own.write("y")
	assert(own.text():find("xy", 1, true))
end

function T.the_history_forgets_the_oldest()
	local own = new(80, 5, { history_bytes = 20000 })
	for i = 1, 5000 do own.write("line " .. i .. "\r\n") end
	assert(own.screen.history.bytes <= 20000)
	assert(own.screen.history.first > 4000)
	eq(own.screen.history:get(own.screen.history.last).stretches[1].text, "line 4996")
end

-- Of all that a program can ask, no answer has anything in it that was shown, named or sent before.
function T.nothing_that_was_shown_comes_back_as_if_it_were_typed()
	local own = new(20, 3)
	own.write("rm -rf\r\n\27]0;rm -rf\7\27]2;rm -rf\7\27]1;rm -rf\7\27]7;file:///rm -rf\7\27]52;c;cm0gLXJm\7\27]8;;https://rm-rf.example\7x")
	for _, ask in ipairs({ "\5", "\27[21t", "\27[20t", "\27[>0q", "\27[c", "\27[>c", "\27[=c", "\27[5n", "\27[6n", "\27[?6n", "\27[18t", "\27[14t", "\27[?u", "\27]52;c;?\7", "\27]7;?\7", "\27]0;?\7", "\27]2;?\7", "\27]8;?\7",
		"\27P$qm\27\\", "\27P$qrm -rf\27\\", "\27P+q726D\27\\", "\27P+qrm\27\\", "\27[1;1;1;1;1;9*y", "\27[1;1;1;9#|", "\27[?2004$p", "\27]4;1;?\7", "\27]10;?\7", "\27]133;A;rm\7", "\27]1337;ReportCellSize\7",
		"\27_Gi=1,a=q;rm\27\\", "\27[0x", "\27[?1;1;1S", "\27[2&w", "\27[&u" }) do
		local answer = own.asked(ask)
		assert(not answer:find("rm", 1, true) and not answer:find("cm0", 1, true), ask:sub(2) .. " -> " .. answer:sub(2))
		assert(not answer:find("[\r\n\1-\26]"), ask:sub(2) .. " has a control character in its answer")
	end
	eq(own.asked("\5"), "")
	eq(own.asked("\27[21t"), "")
	eq(own.asked("\27]52;c;?\7"), "")
	eq(own.asked("\27[1;1;1;1;1;9*y"), "", "what is on the screen isn't told, not even as a sum")
end

-- What a program asks its terminal to do is only told, and whoever hears of it decides.
function T.what_reaches_beyond_the_screen_is_only_told()
	local own = new()
	own.write("\27]52;c;aGVsbG8=\7", "\27]9;done\7", "\27]777;notify;Title;Text\27\\", "\7", "\27]9;4;1;50\7", "\27]133;D;3\7", "\27[8;50;100t", "\27[1t\27[2t\27[3;0;0t\27[?3h")
	eq(#own.events, 6)
	eq(own.events[1].discriminator .. own.events[1].text, "wants to copyhello")
	eq(own.events[2].text, "done")
	eq(own.events[3].title, "Title")
	eq(own.events[4].discriminator, "rang")
	eq(own.events[5].percent, 50)
	eq(own.events[6].exit_code, 3)
	eq(own.screen.columns, 20)
end

-- Names can't pretend to be something else, by control characters, by turning text around, or by their length.
function T.names_are_harmless()
	local own = new()
	own.write("\27]0;a\226\128\174b\194\155c\226\129\166\239\187\191 " .. ("x"):rep(5000) .. "\7")
	eq(own.screen.title:sub(1, 3), "abc")
	assert(#own.screen.title < 600)
	own.write("\27]9;a\226\128\174\nb\7")
	eq(own.events[1].text, "ab")
end

function T.links_lead_only_where_a_browser_or_mail_goes()
	local own = new()
	local function link(to)
		own.write("\27[H\27]8;id=1;" .. to .. "\27\\x\27]8;;\27\\")
		return own.screen:rows()[1].styles[1].look.link
	end
	eq(link("https://a.example/b?c=d"), "https://a.example/b?c=d")
	eq(link("mailto:a@b.example"), "mailto:a@b.example")
	for _, bad in ipairs({ "file:///etc/passwd", "javascript:alert(1)", "data:text/html,x", "ssh://-oProxyCommand=x", "x-man-page://ls", "https:/a", " https://a.example", "https://a.example/\226\128\174", "https://a b" }) do eq(link(bad), nil, bad) end
	assert(link("https://a.example/" .. ("x"):rep(3000)) == nil)
end

function T.nothing_grows_without_an_end()
	local own = new()
	for _ = 1, 100 do own.write("\27[22t", "\27[>1u", "\27]133;A\7", "a\204\129") end
	assert(#own.screen.titles <= 10)
	assert(#own.screen.shown.keyboard <= 17)
	assert(#own.screen:rows()[1].marks <= 16)
	own.write("\r\na" .. ("\204\129"):rep(100000))
	assert(#own.screen:rows()[2].text[1] < 100)
	own.write("\27]0;" .. ("x"):rep(20000000))
	own.write("\7", "\r\nstill here")
	assert(own.text():find("still here", 1, true))
end

-- By Kitty's protocol: only what is sent itself is shown. A name of a file could be anybody's.
function T.pictures()
	local own = new(20, 6, { decompress = function() return nil end })
	own.screen:resize(20, 6, 10, 20)
	local pixels = ("/wAA"):rep(20 * 40 / 1)
	local answer = own.asked("\27_Ga=T,f=24,s=20,v=40,i=7;" .. pixels .. "\27\\")
	eq(answer, "\27_Gi=7;OK\27\\")
	local placed = own.screen:rows()[1].pictures[1]
	eq(placed.columns, 2)
	eq(placed.rows, 2)
	eq(own.screen.x .. "," .. own.screen.y, "3,2")
	local picture = own.screen.pictures:get(7)
	eq(picture.kind .. picture.width .. "x" .. picture.height, "rgb20x40")
	for _, how in ipairs({ "f", "t", "s" }) do
		assert(own.asked("\27_Ga=T,f=100,t=" .. how .. ",i=8;L2V0Yy9wYXNzd2Q=\27\\"):find("^\27_Gi=8;EINVAL"), how)
	end
	eq(own.asked("\27_Ga=T,f=24,s=20,v=40,i=9,q=2;AAAA\27\\"), "")
	own.write("\27_Ga=d,d=i,i=7\27\\")
	eq(#own.screen:rows()[1].pictures, 0)
	eq(new(20, 6).asked("\27_Ga=q,i=1,f=24,s=1,v=1;AAAA\27\\"), "", "without pictures, a program that asks hears nothing")
end

function T.what_a_shell_says_of_its_commands()
	local own = new(20, 5)
	own.write("\27]133;A\7$ \27]133;B\7ls\r\n\27]133;C\7a b\r\n\27]133;D;0\7")
	local rows = own.screen:rows()
	eq(rows[1].marks[1].discriminator .. rows[1].marks[1].column, "prompt1")
	eq(rows[1].marks[2].discriminator .. rows[1].marks[2].column, "typed3")
	eq(rows[2].marks[1].discriminator, "output")
	eq(rows[3].marks[1].exit_code, 0)
end

return T
