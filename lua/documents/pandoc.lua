-- Documents by pandoc (https://pandoc.org, 3.x).
--
--   pandoc.reader(options), pandoc.writer(options), pandoc.converter(options). options: { tools, program, work, typst, reader }
--     program: pandoc. work: where files can be that it needs while it runs (documents.working). typst: the path of Typst, with which it makes PDFs; nil: then it makes none
--     reader: with which the original and what was made of it are compared, if it knows both formats. nil: pandoc's own, which can't miss what it doesn't know, such as a citation in HTML
--
-- What it reads can't be changed in place: it doesn't say where something came from. It's told to read nothing but the document, as one from a stranger can name any file. Pictures beside it come
-- from order.pictures, and those that are in the document come along.
-- It says little of what it leaves out itself. So the converter reads what was made again and compares.
local commands = require("commands.running")
local comparing = require("documents.comparing")
local converters = require("documents.converter")
local documents = require("documents.document")
local folders = require("folders.folder")
local formats = require("documents.formats")
local hash = require("web.hash")
local json = require("web.json")
local made_pandoc = require("commands.made.pandoc")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local tree = require("documents.pandoc_tree")
local working = require("documents.working")

local pandoc = made_pandoc.itself
local M = {}

--: Options = { tools = results.Tools, program = commands.Program, work = working.Work, typst = Optional(String), reader = Optional(documents.Reader) }

-- What pandoc calls each, and what it can do with it. looks: what of an Order's look it takes.
--: Known = { reads = Optional(String), writes = Optional(String), looks = List(String), has_contents = Boolean, has_numbered_headings = Boolean }
local KNOWN = {
	markdown = { reads = "markdown-smart", writes = "markdown-smart-simple_tables-multiline_tables-grid_tables", looks = {}, has_contents = true, has_numbered_headings = false },
	html = { reads = "html", writes = "html", looks = { "css", "template" }, has_contents = true, has_numbered_headings = true },
	docx = { reads = "docx+citations", writes = "docx", looks = { "docx" }, has_contents = true, has_numbered_headings = true },
	odt = { reads = "odt", writes = "odt", looks = { "odt" }, has_contents = true, has_numbered_headings = false },
	pptx = { reads = nil, writes = "pptx", looks = { "pptx" }, has_contents = true, has_numbered_headings = false },
	epub = { reads = "epub", writes = "epub", looks = {}, has_contents = true, has_numbered_headings = true },
	pdf = { reads = nil, writes = "pdf", looks = { "template" }, has_contents = true, has_numbered_headings = true },
	typst = { reads = "typst", writes = "typst", looks = { "template" }, has_contents = true, has_numbered_headings = true },
	latex = { reads = "latex", writes = "latex", looks = { "template" }, has_contents = true, has_numbered_headings = true },
	plain = { reads = nil, writes = "plain", looks = {}, has_contents = true, has_numbered_headings = false },
	rst = { reads = "rst", writes = "rst", looks = {}, has_contents = true, has_numbered_headings = false },
	rtf = { reads = "rtf", writes = "rtf", looks = {}, has_contents = true, has_numbered_headings = false },
	org = { reads = "org", writes = "org", looks = {}, has_contents = false, has_numbered_headings = false },
	mediawiki = { reads = "mediawiki", writes = "mediawiki", looks = {}, has_contents = false, has_numbered_headings = false },
	dokuwiki = { reads = "dokuwiki", writes = "dokuwiki", looks = {}, has_contents = false, has_numbered_headings = false },
	textile = { reads = "textile", writes = "textile", looks = {}, has_contents = false, has_numbered_headings = false },
	ipynb = { reads = "ipynb", writes = "ipynb", looks = {}, has_contents = false, has_numbered_headings = false },
	docbook = { reads = "docbook", writes = "docbook", looks = {}, has_contents = false, has_numbered_headings = false },
	jats = { reads = "jats", writes = "jats", looks = {}, has_contents = false, has_numbered_headings = false },
	asciidoc = { reads = nil, writes = "asciidoc", looks = {}, has_contents = false, has_numbered_headings = false },
	man = { reads = "man", writes = "man", looks = {}, has_contents = false, has_numbered_headings = false },
	fb2 = { reads = "fb2", writes = "fb2", looks = {}, has_contents = false, has_numbered_headings = false },
}
--: is(KNOWN, Map(String, Known))
-- Those with the pictures in them, and those that have pictures in them if they are to have any.
local HOLDS_PICTURES = { docx = true, odt = true, epub = true, ipynb = true, fb2 = true, rtf = true } --: is(HOLDS_PICTURES, Set(String))
local NEEDS_PICTURES = { docx = true, odt = true, epub = true, pptx = true, pdf = true, fb2 = true, rtf = true } --: is(NEEDS_PICTURES, Set(String))
-- Those that keep what is suggested as such.
local KEEPS_SUGGESTIONS = { docx = true, markdown = true } --: is(KEEPS_SUGGESTIONS, Set(String))
-- A text with gaps that pandoc fills (https://pandoc.org/MANUAL.html#templates).
M.TEMPLATE = { name = "template of pandoc", file_extension = "template" } --: is(M.TEMPLATE, documents.Format)

local function all_formats(is_wanted)
	--: is(is_wanted, Function({ Known }, { Boolean }))
	local ids, list = {}, {}
	--: is(ids, List(String)); is(list, List(documents.Format))
	for id, one in pairs(KNOWN) do if is_wanted(one) then ids[#ids + 1] = id end end
	table.sort(ids)
	for i, id in ipairs(ids) do list[i] = formats[id] end
	return list
end
--: is_function(all_formats, { Function({ Known }, { Boolean }) }, { List(documents.Format) })
local function known(format)
	--: is(format, documents.Format)
	for id, one in pairs(KNOWN) do
		local own = formats[id]
		if own and own.name == format.name then return one, id end
	end
	return nil, ""
end
--: is_function(known, { documents.Format }, { Optional(Known), String })

local function runner_of(options)
	--: is(options, Options)
	return running.new({ tools = options.tools, program = options.program, place = options.work.place, environment = {}, is_busy = function() return false end })
end

-- What it says about a mistake has the text in which it is, and why something failed is for everyone to see. Only where it is comes along.
local function without_text(fail)
	--: is(fail, Function({ results.Trouble }, {}))
	return function(trouble)
		--: is(trouble, results.Trouble)
		if trouble.is ~= "failed" then return fail(trouble) end
		local where = trouble.why:match("%(line %d+, column %d+%)")
		fail(results.failed("pandoc can't do this" .. (where and " " .. where or "")))
	end
end
--: is_function(without_text, { Function({ results.Trouble }, {}) }, { Function({ results.Trouble }, {}) })

-- What it said about what it left out.
local function warnings(said, losses)
	--: is(said, String); is(losses, List(results.Loss))
	for line in (said .. "\n["):gmatch("%[WARNING%]%s*(.-)%s*%f[%[]") do
		-- A page needs a title only for itself.
		if not line:find("nonempty <title>", 1, true) and not line:find("^Deprecated") then losses[#losses + 1] = { what = "something", content = line:gsub("%s*\n%s*", " "), why = "pandoc warns of it" } end
	end
end
--: is_function(warnings, { String, List(results.Loss) }, {})

local function read_tree(runner, steps, from, content, more, told, next_)
	--: is(runner, running.Runner); is(steps, results.Steps); is(from, String); is(content, String); is(more, List(made_pandoc.OfPandoc)); is(told, Function({ results.Trouble }, {}))
	--: is(next_, Function({ tree.Read, String, String }, {}))
	local arguments = { pandoc.sandbox(nil), pandoc.from(from), pandoc.to("json"), pandoc.track_changes("all") }
	--: is(arguments, List(made_pandoc.OfPandoc))
	for _, one in ipairs(more) do arguments[#arguments + 1] = one end
	running.ask(runner, steps, pandoc.call(arguments), { is_change = false, input = content }, without_text(told), function(output, said)
		local read, why = tree.read(output)
		if not read then return told(results.failed(why or "")) end
		next_(read, said, output)
	end)
end
--: is_function(read_tree, { running.Runner, results.Steps, String, String, List(made_pandoc.OfPandoc), Function({ results.Trouble }, {}), Function({ tree.Read, String, String }, {}) }, {})

function M.reader(options)
	--: is(options, Options)
	local runner = runner_of(options)
	return { formats = all_formats(function(one) return one.reads ~= nil end), read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		local own = known(original.format)
		local from = own and own.reads
		if not from then return results.later(options.tools, told, results.failed(original.format.name .. " can't be read here")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.WithLosses(documents.Document)))
			read_tree(runner, steps, from, original.content, {}, done, function(read, said)
				local losses = {}
				--: is(losses, List(results.Loss))
				warnings(said, losses)
				local document = { format = original.format, content = original.content, title = read.title, author_names = read.author_names, blocks = read.blocks, change = nil, suggest = nil, read_picture = nil, find_in_source = nil, leads_to = nil }
				--: is(document, documents.Document)
				done(results.with_losses(document, losses))
			end)
		end, told)
	end }
end
--: is_function(M.reader, { Options }, { documents.Reader })

function M.writer(options)
	--: is(options, Options)
	local runner = runner_of(options)
	return { formats = all_formats(function(one) return one.writes ~= nil and one.writes ~= "pdf" end), write = function(new, told)
		--: is(new, documents.New)
		--: is(told, results.Told(results.WithLosses(String)))
		local own = known(new.format)
		local to = own and own.writes
		if not to or to == "pdf" then return results.later(options.tools, told, results.failed(new.format.name .. " can't be written here")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.WithLosses(String)))
			local losses = {}
			--: is(losses, List(results.Loss))
			local text = tree.write(new.blocks, new.title, function(what, why, content) losses[#losses + 1] = { what = what, content = content, why = why } end)
			running.ask(runner, steps, pandoc.call({ pandoc.sandbox(nil), pandoc.from("json"), pandoc.to(to), pandoc.standalone(), pandoc.wrap("none"), pandoc.raw("--output=-") }), { is_change = false, input = text }, without_text(done), function(output, said)
				warnings(said, losses)
				local again = own and own.reads
				if not again then return done(results.with_losses(output, losses)) end
				-- It doesn't say what it leaves out, so that is looked for.
				read_tree(runner, steps, again, output, {}, done, function(after)
					for _, one in ipairs(comparing.lost(new.blocks, after.blocks)) do losses[#losses + 1] = one end
					done(results.with_losses(output, losses))
				end)
			end)
		end, told)
	end }
end
--: is_function(M.writer, { Options }, { documents.Writer })

local TYPES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", svg = "image/svg+xml", webp = "image/webp" } --: is(TYPES, Map(String, String))

-- before: how files of this folder are called where pandoc runs.
--: Beside = { folder = folders.Folder, path = String, before = String }
-- Puts the pictures that a document only names into its tree: next(the JSON). Those that can't be had are only a text then. files: where they are put instead; nil: they are in the tree itself
local function with_pictures(value, folder, files, steps, losses, fail, next_)
	--: is(value, json.Json); is(folder, Optional(folders.Folder)); is(files, Optional(Beside)); is(steps, results.Steps); is(losses, List(results.Loss)); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ json.Json }, {}))
	local pictures = tree.pictures(value)
	local function go(i)
		--: is(i, Number)
		local picture = pictures[i]
		if not picture then return next_(value) end
		local own = schema.items(picture.c) or {}
		local target = schema.items(own[3]) or {}
		local address = schema.text(target[1]) or ""
		if address:find("^data:") then return go(i + 1) end
		local function put(new)
			--: is(new, String)
			picture.c = { is = "list", items = { own[1] or "", own[2] or "", { is = "list", items = { new, target[2] or "" } } } }
			go(i + 1)
		end
		--: is_function(put, { String }, {})
		if files and address:sub(1, #files.path) == files.path then return put(files.before .. address:sub(#files.path + 1)) end
		local function lose(why)
			--: is(why, String)
			losses[#losses + 1] = { what = "a picture", content = address, why = why }
			picture.t = "Span"
			picture.c = { is = "list", items = { own[1] or "", own[2] or "" } }
			go(i + 1)
		end
		--: is_function(lose, { String }, {})
		local path = address:gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16) or 0) end)
		local kind = TYPES[(path:match("%.(%w+)$") or ""):lower()]
		if address:find("^%a[%w+.%-]+:") then return lose("nothing is fetched from elsewhere") end
		if not folder then return lose("nobody said where it is") end
		if not kind then return lose("this isn't a kind of picture that is known here") end
		local names = {}
		--: is(names, List(String))
		for name in path:gmatch("[^/]+") do if name ~= "." then names[#names + 1] = name end end
		local function find(at, k)
			--: is(at, folders.Folder); is(k, Number)
			local name = names[k] or ""
			if path:find("^/") or folders.problem_of_name(name) then return lose("it isn't in the folder that was handed over") end
			steps.now(folders.find(at, name, function(found)
				if found.is == "stopped" then return fail(found) end
				if found.is ~= "done" then return lose(results.why(found)) end
				local entry = found.value
				if entry.is == "folder" and k < #names then return find(entry, k + 1) end
				if entry.is ~= "file" or k < #names then return lose("it isn't a file") end
				steps.now(entry.file.read(function(content)
					if content.is == "stopped" then return fail(content) end
					if content.is ~= "done" then return lose(results.why(content)) end
					if files then
						local called = "picture-" .. i .. "." .. (path:match("%.(%w+)$") or "")
						local add_file = files.folder.add_file
						if not add_file then return lose("there is no place to work in") end
						return steps.now(add_file({ name = called, content = content.value }, function(added)
							if added.is ~= "done" then return fail(added) end
							put(files.before .. called)
						end))
					end
					put("data:" .. kind .. ";base64," .. hash.base64(content.value))
				end))
			end))
		end
		--: is_function(find, { folders.Folder, Number }, {})
		find(folder, 1)
	end
	--: is_function(go, { Number }, {})
	go(1)
end
--: is_function(with_pictures, { json.Json, Optional(folders.Folder), Optional(Beside), results.Steps, List(results.Loss), Function({ results.Trouble }, {}), Function({ json.Json }, {}) }, {})

-- Without the citations, when they were asked to be written out.
local function without_citations(blocks)
	--: is(blocks, List(documents.Block))
	for _, block in ipairs(documents.texts(blocks)) do
		local marks = {}
		--: is(marks, List(documents.Mark))
		for _, mark in ipairs(block.marks) do if mark.is == "citation" then continue else marks[#marks + 1] = mark end end
		block.marks = marks
	end
end

function M.converter(options)
	--: is(options, Options)
	local runner, targets, typst = runner_of(options), {}, options.typst
	--: is(targets, List(converters.Target))
	for _, format in ipairs(all_formats(function(one) return one.writes ~= nil and (one.writes ~= "pdf" or typst ~= nil) end)) do
		local own = known(format)
		local looks = {}
		--: is(looks, List(documents.Format))
		for i, id in ipairs(own and own.looks or {}) do looks[i] = id == "template" and M.TEMPLATE or formats[id] or M.TEMPLATE end
		targets[#targets + 1] = { format = format, looks = looks, has_contents = own ~= nil and own.has_contents, has_numbered_headings = own ~= nil and own.has_numbered_headings, has_written_out_citations = true, takes_pictures = true }
	end
	local converter = nil
	--: is(converter, Optional(converters.Converter))
	local made = { sources = all_formats(function(one) return one.reads ~= nil end), targets = targets, convert = function(order, told)
		--: is(order, converters.Order)
		--: is(told, results.Told(results.WithLosses(converters.Converted)))
		local problem = converter and converters.problem_of(converter, order)
		local source, source_id = known(order.original.format)
		local target, target_id = known(order.target.format)
		local from, to = source and source.reads, target and target.writes
		if problem or not from or not to then return results.later(options.tools, told, results.failed(problem or "this can't be converted here")) end
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.WithLosses(converters.Converted)))
			local files, look, citing = {}, order.look, order.citing
			--: is(files, Map(String, String))
			if look then
				files["look." .. look.format.file_extension] = look.content
				-- pandoc doesn't read a style sheet while it may read nothing else, so it goes in as a part of the page.
				if look.format.file_extension == "css" then files["look.css"] = "<style>\n" .. look.content:gsub("</", "<\\/") .. "\n</style>\n" end
			end
			if citing then
				files["entries.bib"] = citing.entries
				if citing.style then files["style.csl"] = citing.style end
			end
			working.with_files(options.work, files, steps, done, function(folder, place, finish)
				--: is(folder, folders.Folder); is(place, places.Place); is(finish, Function({ results.Result(results.WithLosses(converters.Converted)) }, {}))
				local both, losses = {}, {}
				--: is(both, List(made_pandoc.OfPandoc)); is(losses, List(results.Loss))
				local entries, style = place:child("entries.bib"), place:child("style.csl")
				if citing and entries then
					both[1], both[2] = pandoc.citeproc(), pandoc.bibliography(entries)
					if citing.style and style then both[3] = pandoc.csl(style) end
				end
				-- A PDF is made of Typst, where a citation of something that isn't in a list of what is cited is an error: so it stays the text that it is.
				local pdf_place = target_id == "pdf" and place:child("made.pdf") or nil
				local arguments = { pandoc.sandbox(nil), pandoc.from(from), pandoc.to(target_id == "pdf" and "typst-citations" or to), pandoc.standalone(), pandoc.wrap("none"), pdf_place and pandoc.output(pdf_place) or pandoc.raw("--output=-"), pandoc.track_changes(source_id == "docx" and KEEPS_SUGGESTIONS[target_id] and "all" or "accept") }
				--: is(arguments, List(made_pandoc.OfPandoc))
				for _, one in ipairs(both) do arguments[#arguments + 1] = one end
				if order.title then arguments[#arguments + 1] = pandoc.metadata("title=" .. order.title) end
				if order.has_contents then arguments[#arguments + 1] = pandoc.toc(nil) end
				if order.has_numbered_headings then arguments[#arguments + 1] = pandoc.number_sections(nil) end
				if target_id == "html" then
					arguments[#arguments + 1] = pandoc.embed_resources(nil)
					arguments[#arguments + 1] = pandoc.mathml()
				end
				if target_id == "pdf" and typst then
					arguments[#arguments + 1] = pandoc.pdf_engine(typst)
					-- One that is in Typst itself: without a name Typst fails.
					arguments[#arguments + 1] = pandoc.variable("mainfont:Libertinus Serif")
				end
				local look_place = look and place:child("look." .. look.format.file_extension)
				if look and look_place then
					if look.format.name == M.TEMPLATE.name then arguments[#arguments + 1] = pandoc.template(look_place.path)
					elseif look.format.file_extension == "css" then arguments[#arguments + 1] = pandoc.include_in_header(look_place.path)
					else arguments[#arguments + 1] = pandoc.reference_doc(look_place.path) end
				end
				read_tree(runner, steps, from, order.original.content, both, finish, function(before, said_before, text)
					if citing then without_citations(before.blocks) end
					local function check(converted)
						--: is(converted, converters.Converted)
						local reader, again = options.reader, target and target.reads
						local function compare(old, new)
							--: is(old, List(documents.Block)); is(new, List(documents.Block))
							for _, one in ipairs(comparing.lost(old, new)) do losses[#losses + 1] = one end
							converted.is_checked = true
							finish(results.with_losses(converted, losses))
						end
						--: is_function(compare, { List(documents.Block), List(documents.Block) }, {})
						local function give_up(trouble)
							--: is(trouble, results.Trouble)
							if trouble.is == "stopped" then return finish(trouble) end
							finish(results.with_losses(converted, losses))
						end
						if reader and not citing and documents.format(reader.formats, order.original.format.name) and documents.format(reader.formats, converted.format.name) then
							return steps.now(reader.read(order.original, function(old)
								if old.is ~= "done" then return give_up(old) end
								steps.now(reader.read({ content = converted.content, format = converted.format }, function(new)
									if new.is ~= "done" then return give_up(new) end
									compare(old.value.value.blocks, new.value.value.blocks)
								end))
							end))
						end
						if not again then return finish(results.with_losses(converted, losses)) end
						read_tree(runner, steps, again, converted.content, {}, give_up, function(after) compare(before.blocks, after.blocks) end)
					end
					--: is_function(check, { converters.Converted }, {})
					local function convert(input)
						--: is(input, String)
						running.ask(runner, steps, pandoc.call(arguments), { is_change = false, input = input }, without_text(finish), function(content, said)
							warnings(citing and said or said_before .. said, losses)
							if pdf_place then
								for _, block in ipairs(documents.texts(before.blocks)) do
									for _, mark in ipairs(block.marks) do
										if mark.is == "citation" then for _, one in ipairs(mark.cited) do losses[#losses + 1] = { what = "that something is cited", content = one.key, why = "no list of what is cited was handed over, so it's only a text" } end
										elseif mark.is == "insertion" or mark.is == "deletion" then losses[#losses + 1] = { what = "that something is only suggested", content = block.text:sub(mark.from_byte + 1, mark.to_byte), why = "in the PDF it's as if it were accepted" }
										elseif mark.is == "comment" then losses[#losses + 1] = { what = "a comment", content = mark.text, why = "pandoc puts none into a PDF" }
										else continue end
									end
								end
								return working.read(folder, "made.pdf", steps, finish, function(made_pdf) check({ content = made_pdf, format = order.target.format, is_checked = false }) end)
							end
							check({ content = content, format = order.target.format, is_checked = false })
						end)
					end
					if HOLDS_PICTURES[source_id] and target_id ~= "pdf" or not NEEDS_PICTURES[target_id] and not order.pictures then return convert(order.original.content) end
					-- What this pandoc writes for a picture that is in the tree itself, newer versions of Typst don't know.
					local beside = nil
					--: is(beside, Optional(Beside))
					if target_id == "pdf" then beside = { folder = folder, path = place.path .. "/", before = (place.path:match("[^/]+$") or "") .. "/" } end
					local function from_tree(text_of_tree)
						--: is(text_of_tree, String)
						local value, why = json.read(text_of_tree, tree.DEEPEST)
					if not value then return finish(results.failed(why or "")) end
					with_pictures(value, order.pictures, beside, steps, losses, finish, function(whole)
						arguments[2] = pandoc.from("json")
						convert(json.write(whole))
					end)
					end
					--: is_function(from_tree, { String }, {})
					local media = place:child("media")
					if not HOLDS_PICTURES[source_id] or not media then return from_tree(text) end
					-- Shut in, it doesn't hand the pictures in a document to Typst.
					local taking_out = { pandoc.sandbox(nil), pandoc.from(from), pandoc.to("json"), pandoc.track_changes("accept"), pandoc.extract_media(media) }
					--: is(taking_out, List(made_pandoc.OfPandoc))
					running.ask(runner, steps, pandoc.call(taking_out), { is_change = false, input = order.original.content }, without_text(finish), function(output) from_tree(output) end)
				end)
			end)
		end, told)
	end }
	--: is(made, converters.Converter)
	converter = made
	return made
end
--: is_function(M.converter, { Options }, { converters.Converter })

return M
