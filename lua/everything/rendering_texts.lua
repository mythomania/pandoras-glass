-- Renders texts of other devices (everything.rendered_texts) with the reader that windows have.
--
--   rendering_texts(tools) -> a RenderedTexts. tools: of results
local from_document = require("pages.from_document")
local html = require("pages.html")
local links = require("everything.links")
local markdown = require("documents.markdown")
local rendered_texts = require("everything.rendered_texts")
local results = require("results")
local tree = require("pages.tree")

-- In bytes. Nothing else is done meanwhile, which is about a second here.
local LONGEST = 4 * 2 ^ 20

local function sheet()
	local css = from_document.sheet({ text = "inherit", faint = "var(--pale)", back = "none", raised = "var(--raised)", line = "var(--line)", accent = "var(--accent)", text_px = 16, families = "FONT", fixed_part = 0.9, fixed_families = "var(--code-font, ui-monospace, monospace)",
		word = "inherit", number = "inherit", comment = "inherit", name = "inherit", added = "transparent", removed = "transparent", marked = "transparent" })
	return (css:gsub("html {[^}]*}", ":host { line-height: 1.5 }", 1):gsub("\nbody {", "\n.body {", 1))
end

return function(tools)
	--: is(tools, results.Tools)
	local reader, css = markdown.reader(tools, nil), sheet()
	local own = { read = function(what, told)
		if #what.text > LONGEST then return results.later(tools, told, results.failed("This file is too large to format.")) end
		return reader.read({ content = what.text, format = markdown.FORMAT }, function(result)
			if result.is ~= "done" then return told(result) end
			local page = from_document.page(result.value.value, { colored = function() return nil end })
			local body = tree.all(page.root, "body")[1]
			if not body then return told(results.failed("There is nothing in it.")) end
			body.name, body.attributes.class = "div", "body"
			for _, element in ipairs(tree.all(body, nil)) do
				local at = element.attributes
				if element.name == "img" then at["data-src"], at.src = at.src, nil end
				if at.href and not links.is_followed(at.href) then at.href = nil end
			end
			local rendered = { html = html.written(body), css = css } --: is(rendered, rendered_texts.Rendered)
			told(results.done(rendered))
		end)
	end } --: is(own, rendered_texts.RenderedTexts)
	return own
end
