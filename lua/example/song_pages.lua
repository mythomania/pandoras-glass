-- The songs as pages for browsers on other devices: what web.server's `content` gives. Who sees them is a device that was let in; each
-- window of it has a name of hex digits, "" for the first, and its own address.
--
--   song_pages.sheets(page) -> { [name] = text }: the style sheets. page(look): as examples/songs.lua gives it, for any place
--   song_pages.new(program, files, rtl) -> content. program: of examples/songs.lua. files: { [path] = { type, body } }, what page/build
--     made, the style sheets and examples/songs_page.js, all in "/"
local looks = require("example.song_looks")
local pages = require("ui.page")
local servers = require("web.server")
local song_page = require("example.song_page")
local things = require("ui.things")
local handings = require("example.song_handing")

local M = {}

--: Page = Function({ song_page.Look }, { things.Page })
--: Program = { handing = handings.Handing, page = Function({ String, String }, { String, Page }) }

function M.sheets(page)
	--: is(page, Page)
	return { ["base.css"] = pages.BASE, ["list.css"] = pages.css(page(looks.list)), ["tiles.css"] = pages.css(page(looks.tiles)) }
end
--: is_function(M.sheets, { Page }, { Map(String, String) })

function M.new(program, files, rtl)
	--: is(program, Program)
	--: is(files, Map(String, servers.Content))
	--: is(rtl, Boolean)
	return function(path, device)
		local name = path:match("^/(%x*)$")
		if not name or #name > 8 then return files[path] end
		program.handing:let_in(device)
		local form, page = program.page(device, name)
		return { type = "text/html; charset=utf-8", body = pages.html(page(form == "tiles" and looks.tiles or looks.list), { language = "en", rtl = rtl,
			rows = 100, styles = { "base.css", form .. ".css" }, scripts = { "songs_page.js?place=" .. device .. "&window=" .. name } }) }
	end
end
--: is_function(M.new, { Program, Map(String, servers.Content), Boolean }, { Function({ String, String }, { Optional(servers.Content) }) })

return M
