-- Ebooks (EPUB 3 and 2), which are changed in place: each chapter is a file of XHTML, read and changed as documents.html does it.
--
--   epub.reader(tools) -> a Reader. tools: those of files.formats.zip. epub.FORMAT
--
-- Its blocks are those of all chapters, in the order in which they are read. The table of contents is a file of its own that nothing here changes: it goes on naming a heading as it was. New
-- ebooks: another Writer, such as documents.pandoc. Chapters that are locked fail, as they aren't XHTML then.
local archives = require("documents.archive")
local documents = require("documents.document")
local html = require("documents.html")
local percent = require("web.percent_encoding")
local results = require("results")
local source = require("documents.source_mapped_document")
local tags = require("documents.source_mapped_xml")
local zips = require("files.formats.zip")

local M = {}

M.FORMAT = { name = "EPUB", file_extension = "epub" } --: is(M.FORMAT, documents.DocumentFormat)

local child, children = tags.find_child_element, tags.list_child_elements

-- Where an address leads to, seen from a file in the archive.
local function path_from(path, address)
	--: is(path, String); is(address, String)
	--: returns(String)
	address = address:gsub("[?#].*$", ""):gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16) or 0) end)
	local names = {}
	--: is(names, List(String))
	for name in ((path:match("^(.*/)") or "") .. address):gmatch("[^/]+") do
		if name == ".." then table.remove(names) elseif name ~= "." then names[#names + 1] = name end
	end
	return table.concat(names, "/")
end

local function top_of(text)
	--: is(text, String)
	--: returns(Optional(tags.SourceElement))
	local tree = tags.parse(text, false, false)
	return tree and children(tree, nil)[1]
end

function M.reader(tools)
	--: is(tools, zips.ZipFormatDependencies)
	--: returns(documents.DocumentReader)
	return { supported_formats = { M.FORMAT }, read_document = function(original, told)
		--: is(original, documents.SerializedDocument)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local steps = results.create_operation_sequence()
		steps.set_current_operation(archives.open(tools, original.content, function(opened)
			if opened.discriminator ~= "done" then return told(opened) end
			local archive = opened.value
			local paths, parts, title, author_names = {}, {}, nil, {}
			--: is(paths, List(String)); is(parts, List(String)); is(title, Optional(String)); is(author_names, List(String))
			local function finish()
				local function read(texts)
					--: is(texts, List(String))
					--: returns(Optional(source.ParsedDocument), Optional(String))
					local reading = source.create_parsed_document()
					reading.title = title
					for _, name in ipairs(author_names) do reading.author_names[#reading.author_names + 1] = name end
					for number, text in ipairs(texts) do
						local why = html.add_page(reading, number, text, true)
						if why then return nil, (paths[number] or "") .. ": " .. why end
					end
					return reading, nil
				end
				local language, none = html.create_syntax(read), {}
				--: is(none, List(results.DataLoss))
				local reading, why = language.parse(parts)
				if not reading then return told(results.failed(why or "")) end
				told(results.success_with_data_losses(source.create_document(tools, M.FORMAT, language, { content = original.content, part_texts = parts, parsed_document = reading, is_text = false, pack_parts = function(new, _, heard)
					local files = {}
					--: is(files, Map(String, String))
					for number, text in ipairs(new) do if text ~= parts[number] then files[paths[number] or ""] = text end end
					return archive.write(files, heard)
				end, add_format_functions = function(document, its)
					local numbers = {} --: is(numbers, Map(String, Number))
					for number, path in ipairs(paths) do numbers[path] = number end
					document.link_targets = source.find_link_targets(its, function(part, address)
						local name = address:match("#(.+)$")
						return address:sub(1, 1) == "#" and part or numbers[path_from(paths[part] or "", address)], name and percent.decode(name)
					end)
					document.read_embedded_image = function(picture, heard)
						local at = its.mark_places[picture]
						if not at then return results.deliver_later(tools, heard, results.failed("the image isn't in this EPUB")) end
						return archive.read(path_from(paths[at.part_index] or "", picture.destination), heard)
					end
				end }), none))
			end
			local function read_next(number)
				--: is(number, Number)
				--: returns()
				local path = paths[number]
				if not path then return finish() end
				steps.set_current_operation(archive.read(path, function(text)
					if text.discriminator ~= "done" then return told(text) end
					parts[number] = text.value
					read_next(number + 1)
				end))
			end
			steps.set_current_operation(archive.read("META-INF/container.xml", function(container)
				if container.discriminator ~= "done" then return told(results.failed("it isn't an EPUB")) end
				local top = top_of(container.value)
				local roots = top and child(top, "rootfiles")
				local root = roots and child(roots, "rootfile")
				local package_path = root and tags.find_attribute_by_local_name(root, "full-path")
				if not package_path then return told(results.failed("it isn't an EPUB")) end
				steps.set_current_operation(archive.read(package_path, function(package)
					if package.discriminator ~= "done" then return told(package) end
					local all = top_of(package.value)
					local manifest, spine, about = all and child(all, "manifest"), all and child(all, "spine"), all and child(all, "metadata")
					if not manifest or not spine then return told(results.failed("it isn't an EPUB")) end
					for _, one in ipairs(about and children(about, nil) or {}) do
						local said = tags.get_text_content(package.value, one, false):match("^%s*(.-)%s*$") or ""
						if one.name == "title" and not title and said ~= "" then title = said end
						if one.name == "creator" and said ~= "" then author_names[#author_names + 1] = said end
					end
					local hrefs = {}
					--: is(hrefs, Map(String, String))
					for _, one in ipairs(children(manifest, "item")) do
						if (tags.find_attribute_by_local_name(one, "media-type") or "") == "application/xhtml+xml" and not (" " .. (tags.find_attribute_by_local_name(one, "properties") or "") .. " "):find(" nav ", 1, true) then hrefs[tags.find_attribute_by_local_name(one, "id") or ""] = tags.find_attribute_by_local_name(one, "href") end
					end
					for _, one in ipairs(children(spine, "itemref")) do
						local href = hrefs[tags.find_attribute_by_local_name(one, "idref") or ""]
						if href then paths[#paths + 1] = path_from(package_path, href) end
					end
					if #paths == 0 then return told(results.failed("it has no text chapters")) end
					read_next(1)
				end))
			end))
		end))
		return steps.operation
	end }
end

return M
