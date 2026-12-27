-- Which files are shown as formatted documents, for where they can't be read, such as in a page. everything.document_formats reads them.
--
--   formatted.of(name) -> the format of a file with this name, as an id of documents.formats, or nil. formatted.PACKED: those that aren't text, but archives with it
local texts = require("unicode.texts")

local M = {}

local ENDINGS = { md = "markdown", markdown = "markdown", mdown = "markdown", mkd = "markdown", mkdn = "markdown", html = "html", htm = "html", xhtml = "html", org = "org", docx = "docx", docm = "docx", epub = "epub" } --: is(ENDINGS, Map(String, String))
M.PACKED = { docx = true, epub = true } --: is(M.PACKED, Set(String))

function M.of(name)
	--: is(name, String)
	local ending = name:match("%.([^.]+)$")
	return ending and ENDINGS[texts.fold(ending)] or nil
end
--: is_function(M.of, { String }, { Optional(String) })

return M
