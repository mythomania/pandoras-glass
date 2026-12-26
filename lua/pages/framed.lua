-- A page of HTML from strangers inside a web page of ours: the browser is the engine then (pages.engine is for windows). It gets a frame, <iframe>, with an address of
-- its own on the same server, whose answer has these headers. <iframe srcdoc> would have to do with the policy of our page, which allows no style in the source.
--
--   framed.html(page, links_at) -> the source for the frame, links. page: from html.read, changed by this. links_at: the beginning of an address of ours, on the same server, that
--     nobody can guess, such as "/shown/8c1f…/". Link number n leads to links_at .. n. links[n]: where it led, as it's written in the page. Whoever serves it answers 204 to it, "No
--     Content", with which the page stays where it is, and so learns which link was pressed without a script in the page
--   framed.headers() -> what the source is sent with, by name
--   framed.ATTRIBUTES: of the <iframe>, by name. framed.OUTSIDE: what the Content-Security-Policy of the page around it needs besides
--
-- No script runs in it: neither `sandbox` nor the policy lets one, and html.quieted takes them out. "allow-same-origin" is what lets our script look into it: how high it is
-- (contentDocument.documentElement.scrollHeight, and a ResizeObserver on it), what is selected, and contentWindow.find. With "allow-scripts" beside it, the page could take
-- off its own chains. Events don't reach our script in Chromium.
--
-- The policy isn't enough by itself. Chromium 158 asks for the names of servers in <link rel=dns-prefetch>, preconnect, <iframe src> and pressed links that it then doesn't let through, and
-- fetches <link rel=prerender>. So nothing of that may be in the source. Pictures and styles have to be in it as "data:"; others aren't loaded.
local html = require("pages.html")
local tree = require("pages.tree")

local M = {}

M.ATTRIBUTES = { sandbox = "allow-same-origin", referrerpolicy = "no-referrer" }
--: is(M.ATTRIBUTES, Map(String, String))
M.OUTSIDE = "frame-src 'self'"

function M.headers()
	return { ["Content-Type"] = "text/html; charset=utf-8", ["Referrer-Policy"] = "no-referrer", ["X-Content-Type-Options"] = "nosniff", ["Cache-Control"] = "no-store",
		["Content-Security-Policy"] = "sandbox allow-same-origin; default-src 'none'; style-src 'unsafe-inline' data:; img-src data:; font-src data:; media-src data:; form-action 'none'; base-uri 'none'; frame-ancestors 'self'" }
end
--: is_function(M.headers, {}, { Map(String, String) })

local TYPES = { no = "<!DOCTYPE html>", limited = '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "">', quirks = "" }
--: is(TYPES, Map(String, String))
-- Where a link or a form leads, and how it's opened.
local LEADS = { "href", "xlink:href", "target", "download", "action", "formaction", "formtarget" }

function M.html(page, links_at)
	--: is(page, tree.Page)
	--: is(links_at, String)
	local links = {} --: is(links, List(String))
	for _, element in ipairs(tree.all(html.quieted(page).root, nil)) do
		local name, attributes = element.name:lower(), element.attributes
		if name == "a" or name == "area" or name == "form" or name == "button" or name == "input" then
			local written = (name == "a" or name == "area") and (attributes.href or attributes["xlink:href"]) or nil
			for _, one in ipairs(LEADS) do attributes[one] = nil end
			if written and written:find("^%s*#") then attributes.href = written
			elseif written then
				links[#links + 1] = written
				attributes.href = links_at .. #links
			end
		end
	end
	return (TYPES[page.quirks] or "") .. html.written(page.root), links
end
--: is_function(M.html, { tree.Page, String }, { String, List(String) })

return M
