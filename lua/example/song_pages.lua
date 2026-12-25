-- The songs as pages for browsers on other devices: what web.server's `content` gives. Who sees them is a device that was let in; each
-- window of it has a name of hex digits, "" for the first, and its own address.
--
--   song_pages.sheets(page) -> { [name] = text }: the style sheets. page(look): as examples/songs.lua gives it, for any place
--   song_pages.new(program, files, rtl) -> content. program: of examples/songs.lua. files: web.files, with the style sheets and
--     "songs_page.js", which is examples/songs_page.js with all that it imports (page/build)
local files_of = require("web.files")
local handed_out = require("example.song_handed")
local json = require("web.json")
local keeping = require("ui.kept")
local looks = require("example.song_looks")
local pages = require("ui.page")
local servers = require("web.server")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local things = require("ui.things")
local handings = require("example.song_handing")

local M = {}

-- So many songs before and after one that was seen may be, too.
local AROUND = 50

--: Page = Function({ song_page.Look }, { things.Page })
--: Program = { handing = handings.Handing, page = Function({ String, String }, { String, Page, song_view.View }) }

-- What a page reads before somebody can work with it: so many songs there are, the first ones, and those where it was scrolled to and that
-- were active. What isn't among them takes a trip.
local function read_first(songs, window, text, saved)
	--: is(songs, handed_out.Songs)
	--: is(window, String)
	--: is(text, String)
	--: is(saved, Optional(keeping.Saved))
	local all, is_there = {}, {}
	--: is(all, List(String))
	--: is(is_there, Map(String, Boolean))
	local function add(thing, name, arguments)
		--: is(thing, String)
		--: is(name, String)
		--: is(arguments, List(String))
		local one = ('["%s","%s",[%s]]'):format(thing, name, table.concat(arguments, ","))
		if not is_there[one] then all[#all + 1], is_there[one] = one, true end
	end
	local searched = json.text(text)
	add("kept", "saved", { json.text(window) })
	add("songs", "count", { searched })
	add("songs", "part", { searched, "1" })
	add("songs", "says", {})
	add("songs", "storing", {})
	local function near(id)
		--: is(id, Optional(String))
		if not id then return end
		local where = songs.where(text, id)
		if where.is ~= "here" then return end
		add("songs", "where", { searched, json.text(id) })
		for _, index in ipairs({ where.index - AROUND, where.index + AROUND }) do
			add("songs", "part", { searched, json.number(math.max(1, math.ceil(index / handed_out.PART))) })
		end
	end
	for _, place in pairs(saved and saved.places or {}) do near(place.key) end
	for _, choice in pairs(saved and saved.choices or {}) do near(choice.active) end
	return all
end
--: is_function(read_first, { handed_out.Songs, String, String, Optional(keeping.Saved) }, { List(String) })

function M.sheets(page)
	--: is(page, Page)
	return { ["base.css"] = pages.BASE, ["list.css"] = pages.css(page(looks.list)), ["tiles.css"] = pages.css(page(looks.tiles)) }
end
--: is_function(M.sheets, { Page }, { Map(String, String) })

function M.new(program, files, rtl)
	--: is(program, Program)
	--: is(files, files_of.Files)
	--: is(rtl, Boolean)
	return function(path, device, first)
		local name = path:match("^/(%x*)$")
		if not name or #name > 8 then return files:content(path) end
		local form, page, view = program.page(device, name)
		local _, saved = program.handing:open(device, name)
		local other = form == "tiles" and "list" or "tiles"
		return { type = "text/html; charset=utf-8", body = pages.html(page(form == "tiles" and looks.tiles or looks.list), { language = "en", rtl = rtl,
			rows = 100, styles = { files:address("base.css"), files:address(form .. ".css") }, others = { files:address(other .. ".css") },
			scripts = { files:address("songs_page.js") }, first = first(read_first(program.handing:of(device).songs, name, view:text(), saved)) }) }
	end
end
--: is_function(M.new, { Program, files_of.Files, Boolean }, { Function({ String, String, servers.First }, { Optional(servers.Content) }) })

return M
