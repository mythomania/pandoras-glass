-- Shows a page from strangers in an <iframe> inside a web page of ours. pages.web_engine is for windows.
--
-- No script runs in the frame: `sandbox` and the Content-Security-Policy forbid them, and html.sanitize_page removes them.
-- "allow-same-origin" lets our own script look into the frame: at its height (contentDocument.documentElement.scrollHeight, and a
-- ResizeObserver on it), its selection, and contentWindow.find. Together with "allow-scripts", the page could remove its own sandbox.
-- Events from the frame don't reach our script in Chromium.
--
-- The policy isn't enough. For <link rel=dns-prefetch>, preconnect, <iframe src> and clicked links, Chromium 158 resolves the host names
-- even if the policy blocks the request, and it fetches <link rel=prerender>. So the source must contain none of these. Pictures and style
-- sheets have to be data: URLs, as others aren't loaded.
local html = require("pages.html")
local dom_tree = require("pages.dom_tree")

local M = {}

-- Of the <iframe>.
M.ATTRIBUTES = { sandbox = "allow-same-origin", referrerpolicy = "no-referrer" }
--: is(M.ATTRIBUTES, Map(String, String))
-- The Content-Security-Policy of the page around the frame needs this directive.
M.FRAME_SRC_DIRECTIVE = "frame-src 'self'"

-- For the response that sends the source. An <iframe srcdoc> would inherit the policy of our page, which allows no inline styles.
function M.get_response_headers()
	--: returns(Map(String, String))
	return { ["Content-Type"] = "text/html; charset=utf-8", ["Referrer-Policy"] = "no-referrer", ["X-Content-Type-Options"] = "nosniff", ["Cache-Control"] = "no-store",
		["Content-Security-Policy"] = "sandbox allow-same-origin; default-src 'none'; style-src 'unsafe-inline' data:; img-src data:; font-src data:; media-src data:; form-action 'none'; base-uri 'none'; frame-ancestors 'self'" }
end

local DOCTYPES = { no = "<!DOCTYPE html>", limited = '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "">', quirks = "" }
--: is(DOCTYPES, Map(String, String))
local NAVIGATION_ATTRIBUTES = { "href", "xlink:href", "target", "download", "action", "formaction", "formtarget" }

-- Changes the page. Returns the source for the frame and the URLs of its links as they were written.
-- link_url_prefix: a URL on our server that nobody can guess, such as "/shown/8c1f…/". Link number n leads to link_url_prefix .. n. Respond
-- to it with 204 No Content, which leaves the page where it is. That way the server learns of clicks without a script in the page.
function M.create_source(page, link_url_prefix)
	--: is(page, dom_tree.Page)
	--: is(link_url_prefix, String)
	--: returns(String, List(String))
	local link_urls = {} --: is(link_urls, List(String))
	for _, element in ipairs(dom_tree.list_descendant_elements(html.sanitize_page(page).root)) do
		local name, attributes = element.name:lower(), element.attributes
		if name == "a" or name == "area" or name == "form" or name == "button" or name == "input" then
			local url = (name == "a" or name == "area") and (attributes.href or attributes["xlink:href"]) or nil
			for _, attribute_name in ipairs(NAVIGATION_ATTRIBUTES) do attributes[attribute_name] = nil end
			if url and url:find("^%s*#") then attributes.href = url
			elseif url then
				link_urls[#link_urls + 1] = url
				attributes.href = link_url_prefix .. #link_urls
			end
		end
	end
	return (DOCTYPES[page.quirks_mode] or "") .. html.serialize(page.root), link_urls
end

return M
