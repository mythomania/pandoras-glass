-- Writes a page of a website as HTML, with a navigation that is a list of links.
local source_mapped_xml = require("documents.source_mapped_xml")

local M = {}

-- link_url: Relative to the page, or absolute.
--: WebsiteNavigationLink = { link_url = String, link_label = String, is_link_to_this_page = Boolean }
-- page_language_tag: The language of the page, such as "en" (BCP 47).
-- title_in_browser: For the tab, bookmarks and search engines.
-- search_description: What search engines and previews show, or nil.
-- stylesheet_urls: Relative to the page, or absolute.
-- content_html: What the page is about, which isn't escaped.
--: WebsitePageHtmlParts = { page_language_tag = String, title_in_browser = String, search_description = Optional(String), stylesheet_urls = List(String), navigation_links = List(WebsiteNavigationLink), content_html = String }

function M.serialize_website_page_html(page_parts)
	--: is(page_parts, WebsitePageHtmlParts)
	--: returns(String)
	local escape_text, description = source_mapped_xml.escape_text, page_parts.search_description
	local html_lines = { "<!DOCTYPE html>", '<html lang="' .. escape_text(page_parts.page_language_tag) .. '">', "<head>", '<meta charset="utf-8"/>', '<meta name="viewport" content="width=device-width, initial-scale=1"/>', "<title>" .. escape_text(page_parts.title_in_browser) .. "</title>" } --: is(html_lines, List(String))
	if description then html_lines[#html_lines + 1] = '<meta name="description" content="' .. escape_text(description) .. '"/>' end
	for _, stylesheet_url in ipairs(page_parts.stylesheet_urls) do html_lines[#html_lines + 1] = '<link rel="stylesheet" href="' .. escape_text(stylesheet_url) .. '"/>' end
	html_lines[#html_lines + 1] = "</head>\n<body>"
	if #page_parts.navigation_links > 0 then
		html_lines[#html_lines + 1] = "<nav>\n<ul>"
		for _, link in ipairs(page_parts.navigation_links) do html_lines[#html_lines + 1] = '<li><a href="' .. escape_text(link.link_url) .. '"' .. (link.is_link_to_this_page and ' aria-current="page"' or "") .. ">" .. escape_text(link.link_label) .. "</a></li>" end
		html_lines[#html_lines + 1] = "</ul>\n</nav>"
	end
	html_lines[#html_lines + 1] = "<main>\n" .. page_parts.content_html .. "</main>\n</body>\n</html>\n"
	return table.concat(html_lines, "\n")
end

return M
