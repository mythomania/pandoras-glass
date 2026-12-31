-- Lists document formats by a short ID, so that readers and writers of the same format use the same name for it.
local documents = require("documents.document")

local M = {}

local function add(id, name, file_extension)
	--: is(id, String); is(name, String); is(file_extension, String)
	--: returns()
	M[id] = { name = name, file_extension = file_extension }
end
--: is(M, Map(String, documents.DocumentFormat))

add("markdown", "Markdown", "md")
add("html", "HTML", "html")
add("plain", "plain text", "txt")
add("docx", "Word (docx)", "docx")
add("epub", "EPUB", "epub")
add("pdf", "PDF", "pdf")
add("odt", "OpenDocument text (odt)", "odt")
add("rtf", "Rich Text (rtf)", "rtf")
add("doc", "Word 97 (doc)", "doc")
add("pptx", "PowerPoint (pptx)", "pptx")
add("odp", "OpenDocument slides (odp)", "odp")
add("xlsx", "Excel (xlsx)", "xlsx")
add("ods", "OpenDocument table (ods)", "ods")
add("csv", "CSV", "csv")
add("latex", "LaTeX", "tex")
add("typst", "Typst", "typ")
add("rst", "reStructuredText", "rst")
add("org", "Org", "org")
add("asciidoc", "AsciiDoc", "adoc")
add("mediawiki", "MediaWiki", "wiki")
add("dokuwiki", "DokuWiki", "dokuwiki")
add("textile", "Textile", "textile")
add("ipynb", "Jupyter notebook", "ipynb")
add("docbook", "DocBook", "dbk")
add("jats", "JATS", "xml")
add("man", "man page", "1")
add("fb2", "FictionBook", "fb2")
add("css", "CSS", "css")
add("png", "PNG", "png")
add("jpeg", "JPEG", "jpg")
add("tiff", "TIFF", "tif")

return M
