-- The songs as pages (example.song_pages), without a browser: what a page brings along, and that it holds no word for its device.
local files_of = require("web.files")
local handed_out = require("example.song_handed")
local json = require("web.json")
local keeping = require("ui.kept")
local persons = require("ui.person")
local song_pages = require("example.song_pages")
local song_view = require("example.song_view")
local support = ...
local eq = support.eq

local T = {}

local DEVICE = ("d"):rep(32)

local function program_of(saved)
	return support.example("songs")({ person = persons.new(support.style(16).fonts, 1, false), now_ms = function() return 0 end, count = 1000, saved = saved })
end

-- The page of that window, and what was asked for it, each as it's asked.
local function page_of(program, window)
	local files = files_of.new({ ["base.css"] = "", ["list.css"] = "a", ["tiles.css"] = "b", ["songs_page.js"] = "c" })
	local asked = {}
	local content = song_pages.new(program, files, false)("/" .. window, DEVICE, function(all)
		for _, one in ipairs(all) do
			assert(json.read(one), one)
			asked[#asked + 1], asked[one] = one, true
		end
		return '[["songs","part",["</script><!--",1],"\\u003c"]]'
	end)
	return content.body, asked, files
end

function T.a_page_brings_along_what_it_reads_first()
	local program = program_of()
	local html, asked, files = page_of(program, "")
	for _, one in ipairs({ '["kept","saved",[""]]', '["songs","count",[""]]', '["songs","part",["",1]]', '["songs","says",[]]' }) do assert(asked[one], one) end
	eq(#asked, 4)
	assert(html:find('<script type="application/json">[["songs","part",["\\u003c/script>\\u003c!--",1],"\\u003c"]]</script>', 1, true), "it can't end the script")
	eq(html:find(DEVICE, 1, true), nil, "it doesn't say whose it is")
	assert(html:find(('<link rel="stylesheet" href="%s">'):format(files:address("list.css")), 1, true))
	assert(html:find(('<link rel="stylesheet" href="%s" media="not all">'):format(files:address("tiles.css")), 1, true))
	assert(html:find(('<script type="module" src="%s"></script>'):format(files:address("songs_page.js")), 1, true))
end

function T.also_where_one_was()
	local program = program_of()
	local songs = program.handing:of(DEVICE).songs
	local far, active
	songs.step("", nil, 555, function(found) far = found end)
	songs.step("", nil, 210, function(found) active = found end)
	local here = songs.where("", far.id).index
	program.handing:of(DEVICE).kept.save("5", "tiles", { places = { ["songs/list"] = { key = far.id, index = here, offset = 3 } }, fields = {}, focus = {},
		choices = { songs = { keys = {}, active = active.id, from = nil } } })
	local html, asked, files = page_of(program, "5")
	assert(html:find(('<link rel="stylesheet" href="%s">'):format(files:address("tiles.css")), 1, true), "as it was shown")
	for _, id in ipairs({ far.id, active.id }) do assert(asked[('["songs","where",["","%s"]]'):format(id)], id) end
	for _, index in ipairs({ here - 50, here + 50, 210 - 50, 210 + 50 }) do
		local part = ('["songs","part",["",%d]]'):format(math.ceil(index / handed_out.PART))
		assert(asked[part], part)
	end
	assert(#asked <= 10, "nothing else")
	local _, others = page_of(program, "6")
	eq(#others, 4, "another window is a new one")
end

function T.a_place_has_only_its_own()
	local program = program_of()
	local one, two = program.handing:of("a"), program.handing:of("b")
	local first, how
	one.songs.step("", nil, 1, function(found) first = found.id end)
	local function ended(what) how = what end
	one.songs.rename(first, "Aaa", ended) eq(how.is, "done")
	eq(one.songs.says().back ~= nil, true) eq(two.songs.says().back, nil)
	two.songs.undo(false, ended) eq(how.is, "refused") eq(two.songs.get(first).song.title, "Aaa")
	program.handing:of("a").songs.undo(false, ended) eq(how.is, "done", "the same place, however often it's handed out")
	two.kept.save("1", "tiles", { places = {}, fields = {}, focus = {}, choices = {} })
	eq(one.kept.saved("1").form, "list") eq(two.kept.saved("1").form, "tiles")
	eq(table.concat(program.handing:places(), " "), "a b window")
	program.handing:let_out("a") eq(table.concat(program.handing:places(), " "), "b window")
	eq(program.handing:of("a").songs.says().forth, nil, "whoever comes there later starts anew")
	-- Kept with the rest, by place.
	local again = program_of(support.through_text(program.out()))
	eq(again.handing:of("b").kept.saved("1").form, "tiles")
end

-- Two windows of a device have one history, and what the second does can come between an undo and the question what it took back.
function T.an_undo_ends_whatever_the_other_window_does()
	local program = program_of()
	local songs = {}
	for name, f in pairs(program.handing:of(DEVICE).songs) do songs[name] = f end
	local undo, kept = songs.undo, keeping.new()
	songs.undo = function(redo, ended)
		undo(redo, ended)
		undo(redo, function() end)
	end
	local first
	songs.step("", nil, 1, function(found) first = found.id end)
	songs.rename(first, "Aaa", function() end)
	local view = song_view.new({ songs = songs, kept = kept, now_ms = function() return 0 end, form = "list", again = function() end })
	view:undo(false)
	eq(songs.get(first).song.title ~= "Aaa", true, "it was done") eq(kept:asking():is_busy(), false, "the keys don't wait for more")
end

return T
