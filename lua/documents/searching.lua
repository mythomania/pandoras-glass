-- What is written in a file, so that it can be found by it (docs/finding.md). A File doesn't say what it is: that is told by the name, if it has one here, or else by how it begins.
--
--   searching.new({ tools, reader, sheets, most_bytes }) -> Texts:
--     read_text(file, name, told): a files.finding.ReadText: all that is written in it. nil: nobody here can read it as a text, such as a picture. It fails if it's in a format that can be read, but
--       can't be, as it's broken, locked or larger than most_bytes
--     read_document(file, name, told): the Document, to say where in it something is, or nil likewise: document.find has the passages. Fails for a spreadsheet
--       A text that goes on from one paragraph to the next is found in the file, but is no passage
--   reader: for all formats of documents. sheets: what has tables, by its format. open(file): its Tables. Of these, the values are read, and the names of the tables
--   searching.format(begins, name, formats) -> which of these it is, or nil. begins: the first searching.BEGINS bytes, or all if it has fewer
--
-- Each search with these reads everything again; finding.indexed files the texts instead. What stands in pictures isn't found, unless the reader reads them. A text without a name for its format has to be UTF-8.
local documents = require("documents.document")
local files = require("files.file")
local is_utf8 = require("web.json").is_utf8
local known = require("documents.formats")
local results = require("results")
local tables = require("tables.table")

local M = {}

--: local Running = results.Running
--: Sheet = { format = documents.Format, open = Function({ files.File }, { tables.Tables }) }
--: Options = { tools = results.Tools, reader = documents.Reader, sheets = List(Sheet), most_bytes = Number }
--: Texts = { read_text = Function({ files.File, Optional(String), results.Told(Optional(results.Content(String))) }, { Running }), read_document = Function({ files.File, Optional(String), results.Told(Optional(documents.Document)) }, { Running }) }
--: Read = { format = documents.Format, content = String }

M.BEGINS = 4096

-- "mimetype" is the first file in EPUB (OCF 3.3, 4.3) and OpenDocument (1.3, part 2, 3.3), and isn't packed. In Office Open XML, "[Content_Types].xml" is somewhere, and the folder says which one it is.
local function packed_name(begins)
	--: is(begins, String)
	local function has(text) return begins:find(text, 1, true) ~= nil end
	--: is_function(has, { String }, { Boolean })
	if has("mimetypeapplication/epub+zip") then return "epub" end
	if has("mimetypeapplication/vnd.oasis.opendocument.text") then return "odt" end
	if has("mimetypeapplication/vnd.oasis.opendocument.spreadsheet") then return "ods" end
	if has("mimetypeapplication/vnd.oasis.opendocument.presentation") then return "odp" end
	if has("word/") then return "docx" end
	if has("xl/") then return "xlsx" end
	if has("ppt/") then return "pptx" end
	return nil
end
--: is_function(packed_name, { String }, { Optional(String) })

local function name_of(begins)
	--: is(begins, String)
	if begins:sub(1, 4) == "PK\3\4" then return packed_name(begins) end
	if begins:sub(1, 5) == "%PDF-" then return "pdf" end
	if begins:sub(1, 5) == "{\\rtf" then return "rtf" end
	-- The last letter may go on after what is known here.
	local whole = #begins < M.BEGINS and begins or begins:gsub("[\192-\255][\128-\191]*$", "")
	if begins:find("\0", 1, true) or not is_utf8(whole) then return nil end
	local first = begins:gsub("^\239\187\191", ""):match("^%s*(<!?%a+[^>]*)")
	if first and (first:lower():find("^<!doctype%s+html") or first:lower():find("^<html")) then return "html" end
	return "plain"
end
--: is_function(name_of, { String }, { Optional(String) })

function M.format(begins, name, formats)
	--: is(begins, String); is(name, Optional(String)); is(formats, List(documents.Format))
	local ending = name and name:match("%.([^.]+)$")
	if ending then for _, one in ipairs(formats) do if one.file_extension == ending:lower() then return one end end end
	local by_content = known[name_of(begins) or ""]
	return by_content and documents.format(formats, by_content.name)
end
--: is_function(M.format, { String, Optional(String), List(documents.Format) }, { Optional(documents.Format) })

function M.new(options)
	--: is(options, Options)
	local tools, reader, most_bytes = options.tools, options.reader, options.most_bytes
	local formats = {}
	--: is(formats, List(documents.Format))
	for _, one in ipairs(reader.formats) do formats[#formats + 1] = one end
	for _, one in ipairs(options.sheets) do formats[#formats + 1] = one.format end

	-- What it is, and all of it; next_(nil) if it's nothing of all this.
	local function recognize(steps, file, name, fail, next_)
		--: is(steps, results.Steps); is(file, files.File); is(name, Optional(String))
		--: is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(Read) }, {}))
		steps.now(file.read_part({ from_byte = 0, count_bytes = M.BEGINS }, function(first)
			if first.is ~= "done" then return fail(first) end
			local begins = first.value
			local format, size = M.format(begins, name, formats), file.size_bytes
			if not format then return next_(nil) end
			if #begins < M.BEGINS and #begins <= most_bytes then return next_({ format = format, content = begins }) end
			if size and size > most_bytes then return fail(results.failed("it's too large to be searched")) end
			steps.now(file.read_part({ from_byte = 0, count_bytes = most_bytes + 1 }, function(all)
				if all.is ~= "done" then return fail(all) end
				if #all.value > most_bytes then return fail(results.failed("it's too large to be searched")) end
				next_({ format = format, content = all.value })
			end))
		end))
	end
	--: is_function(recognize, { results.Steps, files.File, Optional(String), Function({ results.Trouble }, {}), Function({ Optional(Read) }, {}) }, {})

	local function read_document(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(documents.Document)))
		local steps = results.steps()
		recognize(steps, file, name, told, function(read)
			if not read then return told(results.done(nil)) end
			steps.now(reader.read({ content = read.content, format = read.format }, function(document)
				if document.is ~= "done" then return told(document) end
				told(results.done(document.value.value))
			end))
		end)
		return steps.running
	end
	--: is_function(read_document, { files.File, Optional(String), results.Told(Optional(documents.Document)) }, { Running })

	local function read_sheet(steps, sheet, file, told)
		--: is(steps, results.Steps); is(sheet, Sheet); is(file, files.File); is(told, results.Told(Optional(String)))
		steps.now(tables.open_all(sheet.open(file), function(listed)
			if listed.is ~= "done" then return told(listed) end
			local lines, at = {}, 0
			--: is(lines, List(String))
			local function next_one()
				at = at + 1
				local one = listed.value[at]
				if not one then return told(results.done(table.concat(lines, "\n"))) end
				lines[#lines + 1] = one.name
				steps.now(results.list_all(tables.list_rows(one, {}), function(rows)
					--: is(rows, results.Result(List(tables.Row)))
					if rows.is ~= "done" then return told(rows) end
					for _, row in ipairs(rows.value) do for _, value in ipairs(row.values) do lines[#lines + 1] = tables.text(value) end end
					next_one()
				end))
			end
			--: is_function(next_one, {}, {})
			next_one()
		end))
	end
	--: is_function(read_sheet, { results.Steps, Sheet, files.File, results.Told(Optional(String)) }, {})

	return { read_document = read_document, read_text = function(file, name, told)
		local steps = results.steps()
		recognize(steps, file, name, told, function(read)
			if not read then return told(results.done(nil)) end
			for _, one in ipairs(options.sheets) do if one.format.name == read.format.name then return read_sheet(steps, one, file, told) end end
			steps.now(reader.read({ content = read.content, format = read.format }, function(document)
				if document.is ~= "done" then return told(document) end
				local text = documents.plain(document.value.value.blocks)
				if not is_utf8(text) then return told(results.failed("its text isn't UTF-8")) end
				told(results.done(text))
			end))
		end)
		return steps.running
	end }
end
--: is_function(M.new, { Options }, { Texts })

return M
