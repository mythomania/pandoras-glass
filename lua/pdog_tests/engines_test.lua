-- What pages from strangers are made into for the engines that show them (lua/pages/sandboxed_iframe.lua, engine_control.lua).
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local engine_control = require("pages.engine_control")
local M = {}

function M.a_frame_gets_no_more_than_it_should()
	local eq, framed, html = support.eq, require("pages.sandboxed_iframe"), require("pages.html")
	local source, links = framed.create_source((html.parse_page("<!doctype html><link rel=preconnect href=//x><base href=//x><a href=' b.html ' target=_top ping=//x>b</a><a href='#c'>c</a><a href='javascript:d()' onclick=d()>d</a><svg><a xlink:href=e>e</a></svg><form action=//x><button formaction=//x>f</button></form><script>g</script>")), "/pressed/")
	eq(source, "<!DOCTYPE html><html><head></head><body><a href=\"/pressed/1\">b</a><a href=\"#c\">c</a><a>d</a><svg><a href=\"/pressed/2\">e</a></svg><form><button>f</button></form></body></html>")
	eq(table.concat(links, "|"), " b.html |e")
end
function M.addresses_are_told_as_they_were_written()
	local eq, at = support.eq, engine_control.PAGE_URL
	eq(engine_control.original_url_from_engine_url(at .. "a/b.png?c#d"), "a/b.png?c#d")
	eq(engine_control.original_url_from_engine_url(engine_control.PAGE_ORIGIN .. "/" .. ("-/"):rep(23) .. "a.png"), "../a.png")
	eq(engine_control.original_url_from_engine_url(engine_control.PAGE_ORIGIN .. "/" .. ("-/"):rep(21) .. "a/b.png"), "../../../a/b.png")
	eq(engine_control.original_url_from_engine_url(engine_control.PAGE_ORIGIN .. "/a/b.png"), "/a/b.png")
	eq(engine_control.original_url_from_engine_url(engine_control.PAGE_ORIGIN .. "/written/mailto%3Aann%40example.org"), "mailto:ann@example.org")
	eq(engine_control.original_url_from_engine_url("https://example.org/-/a"), "https://example.org/-/a")
end

return M
