-- Renders texts of other devices (everything.rendered_texts) with the reader that windows have.
--
--   rendering_texts({ tools, path_of, web, can_change }) -> a RenderedTexts. tools: of results. path_of(file): where one of the files that the device got is, or nil. can_change: whether the device may change files
--     web: nil: nothing is loaded from the web. may(path, address), get(address, path, is_once, told): as everything.web_loading has it. allow(path, done): all pictures of that file; done(why)
local chat_pieces = require("everything.chat_pieces")
local documents = require("documents.document")
local files = require("files.file")
local formats = require("everything.document_formats")
local formatted = require("everything.formatted")
local zips = require("files.formats.zip")
local from_document = require("pages.from_document")
local html = require("pages.html")
local in_memory = require("files.in_memory")
local links = require("everything.links")
local recognized = require("everything.recognized")
local recognizing = require("media.recognizing")

local remote_pictures = require("everything.remote_pictures")
local rendered_texts = require("everything.rendered_texts")
local results = require("results")
local text_files = require("everything.text_files")
local tree = require("pages.tree")
local way = require("everything.way")


--: Web = { may = Function({ Optional(String), String }, { Boolean }), get = Function({ String, Optional(String), Boolean, remote_pictures.Heard }, { results.Running }), allow = Function({ String, Function({ Optional(String) }, {}) }, {}) }
--: Held = { format = String, file = files.File, changed = Optional(Number), size = Optional(Number), document = documents.Document }
--: extends(zips.Tools, results.Tools)
--: Options = { tools = zips.Tools, path_of = Function({ files.File }, { Optional(String) }), web = Optional(Web), can_change = Boolean }

-- In bytes. Nothing else is done meanwhile, which is about a second here.
local LONGEST = 4 * 2 ^ 20
-- An archive, most of which is pictures.
local LONGEST_PACKED = 64 * 2 ^ 20
local CHAT = "sillytavern_chat"


local function sheet()
	local css = from_document.sheet({ text = "inherit", faint = "var(--pale)", back = "none", raised = "var(--raised)", line = "var(--line)", accent = "var(--accent)", text_px = 16, families = "FONT", fixed_part = 0.9, fixed_families = "var(--code-font, ui-monospace, monospace)",
		word = "inherit", number = "inherit", comment = "inherit", name = "inherit", added = "transparent", removed = "transparent", marked = "transparent" })
	return (css:gsub("html {[^}]*}", ":host { line-height: 1.5 }", 1):gsub("\nbody {", "\n.body {", 1))
end

-- What a browser shows as a picture. Nothing else is handed out, as the device chooses the address.
local PICTURES = { "\137PNG", "\255\216\255", "GIF8", "BM" } --: is(PICTURES, List(String))
local function is_picture(bytes)
	--: is(bytes, String)
	for _, one in ipairs(PICTURES) do if bytes:sub(1, #one) == one then return true end end
	return bytes:sub(1, 4) == "RIFF" and bytes:sub(9, 12) == "WEBP" or bytes:sub(5, 8) == "ftyp" or recognizing.picture(bytes) == "SVG"
end

return function(o)
	--: is(o, Options)
	local tools, web = o.tools, o.web
	local readers, css = formats.readers(tools), sheet()
	-- The last archive that was read, for the pictures in it.
	local held = nil --: is(held, Optional(Held))
	local function path_of(file)
		--: is(file, Optional(files.File))
		return file and o.path_of(file) or nil
	end
	--: is_function(path_of, { Optional(files.File) }, { Optional(String) })
	local function fail(told, why)
		--: is(told, Function({ results.Trouble }, {})); is(why, String)
		tools.wake(function() told({ is = "failed", why = why }) end, tools.now_ms())
		return { stop = function() end }
	end
	--: is_function(fail, { Function({ results.Trouble }, {}), String }, { results.Running })
	local TOO_LARGE, UNKNOWN = "This file is too large to format.", "Unsupported format."
	-- The document in an archive. is_kept: for its pictures.
	local function read_packed(file, format, is_kept, told)
		--: is(file, files.File); is(format, String); is(is_kept, Boolean); is(told, results.Told(documents.Document))
		local one, now, steps = readers[format], held, results.steps()
		if now and now.format == format and now.file.is_same_as(file) and now.changed == file.changed_at_unix_seconds and now.size == file.size_bytes then return results.later(tools, told, results.done(now.document)) end
		if not one then return fail(told, UNKNOWN) end
		if (file.size_bytes or 0) > LONGEST_PACKED then return fail(told, TOO_LARGE) end
		steps.now(file.read(function(content)
			if content.is ~= "done" then return told(content) end
			steps.now(one.reader.read({ content = content.value, format = one.format }, function(result)
				if result.is ~= "done" then return told(result) end
				if is_kept then held = { format = format, file = file, changed = file.changed_at_unix_seconds, size = file.size_bytes, document = result.value.value } end
				told(results.done(result.value.value))
			end))
		end))
		return steps.running
	end
	--: is_function(read_packed, { files.File, String, Boolean, results.Told(documents.Document) }, { results.Running })
	-- found(body, sources, document)
	local function rendered_of(text, format, file, instead, told, found)
		--: is(text, String); is(format, String); is(file, Optional(files.File)); is(instead, Optional(from_document.Instead)); is(told, Function({ results.Trouble }, {})); is(found, Function({ tree.Element, Map(tree.Element, documents.Block), documents.Document }, {}))
		local one = readers[format]
		if #text > LONGEST then return fail(told, TOO_LARGE) end
		local function render(document)
			--: is(document, documents.Document)
			local page, sources = from_document.page(document, { colored = function() return nil end, instead = instead })
			local body = tree.all(page.root, "body")[1]
			if not body then return told(results.failed("It's empty.")) end
			found(body, sources, document)
		end
		--: is_function(render, { documents.Document }, {})
		if file and formatted.PACKED[format] then return read_packed(file, format, true, function(result) if result.is == "done" then render(result.value) else told(result) end end) end
		if not one then return fail(told, UNKNOWN) end
		return one.reader.read({ content = text, format = one.format }, function(result) if result.is == "done" then render(result.value.value) else told(result) end end)
	end
	--: is_function(rendered_of, { String, String, Optional(files.File), Optional(from_document.Instead), Function({ results.Trouble }, {}), Function({ tree.Element, Map(tree.Element, documents.Block), documents.Document }, {}) }, { results.Running })
	-- A list or a quote has no text itself, but what is in it has.
	local function first_text(element, sources)
		--: is(element, tree.Element); is(sources, Map(tree.Element, documents.Block))
		for _, one in ipairs(tree.all(element, nil)) do
			local block = sources[one]
			if not block then continue end
			if block.is == "paragraph" then if block.text ~= "" then return block end
			elseif block.is == "heading" then if block.text ~= "" then return block end
			elseif block.is == "code" then if block.text ~= "" then return block end
			else end
		end
		return nil
	end
	--: is_function(first_text, { tree.Element, Map(tree.Element, documents.Block) }, { Optional(documents.TextBlock) })
	-- body: of from_document. Gives what goes to the other device.
	local function handed_out(body, after)
		--: is(body, tree.Element); is(after, Optional(String))
		body.name, body.attributes.class = "div", "body"
		for _, element in ipairs(tree.all(body, nil)) do
			local at = element.attributes
			if element.name == "img" then at["data-src"], at.src = at.src, nil end
			if at.href and not links.is_followed(at.href) then at.href = nil end
		end
		local rendered = { html = html.written(body), css = css, next = after } --: is(rendered, rendered_texts.Rendered)
		return rendered
	end
	--: is_function(handed_out, { tree.Element, Optional(String) }, { rendered_texts.Rendered })
	local own = { read = function(what, told)
		local path = path_of(what.file)
		local function instead(address)
			local remote = links.loaded(address)
			if not remote or not web or what.is_once or web.may(path, remote) then return nil end
			local offer = links.offer(remote)
			local own = { says = offer.says, to = o.can_change and offer.to or nil } --: is(own, Optional(from_document.Offer))
			return own
		end
		--: is(instead, from_document.Instead)
		local file = what.file
		if what.format == CHAT and file then
			local steps = results.steps()
			steps.now(chat_pieces.read(file, what.from, function(piece)
				if piece.is ~= "done" then return told(piece) end
				steps.now(rendered_of(piece.value.markdown, "chat_markdown", nil, instead, told, function(body) told(results.done(handed_out(body, piece.value.next))) end))
			end))
			return steps.running
		end
		return rendered_of(what.text, what.format, file, instead, told, function(body) told(results.done(handed_out(body, nil))) end)
	end, read_beginning = function(wanted, told)
		local file, one, steps = wanted.file, readers[wanted.format == CHAT and "chat_markdown" or wanted.format], results.steps()
		if not one then return fail(told, UNKNOWN) end
		local function render(document)
			--: is(document, documents.Document)
			local body = tree.all(from_document.page(formats.beginning(document), { colored = function() return nil end, instead = nil }).root, "body")[1]
			if not body or #document.blocks == 0 then return told(results.failed("It's empty.")) end
			for _, element in ipairs(tree.all(body, "img")) do
				local alt = element.attributes.alt
				element.name, element.attributes = "span", {}
				if alt then tree.add(element, tree.text(alt)) end
			end
			told(results.done(handed_out(body, nil)))
		end
		--: is_function(render, { documents.Document }, {})
		if wanted.format == CHAT then
			steps.now(file.read_part({ from_byte = 0, count_bytes = recognized.MOST_BYTES }, function(begins)
				if begins.is ~= "done" then return told(begins) end
				if not recognized.is(begins.value, CHAT) then return told(results.failed("It isn't a chat.")) end
				steps.now(chat_pieces.read(file, nil, function(piece)
					if piece.is ~= "done" then return told(piece) end
					steps.now(one.reader.read({ content = piece.value.markdown, format = one.format }, function(result) if result.is == "done" then render(result.value.value) else told(result) end end))
				end))
			end))
			return steps.running
		end
		if formatted.PACKED[wanted.format] then return read_packed(file, wanted.format, false, function(result) if result.is == "done" then render(result.value) else told(result) end end) end
		local function read(bytes)
			--: is(bytes, Number)
			steps.now(file.read_part({ from_byte = 0, count_bytes = bytes }, function(part)
				if part.is ~= "done" then return told(part) end
				local content = text_files.whole_letters(part.value, #part.value)
				if not text_files.is_text(content) then return told(results.failed("Its encoding isn't UTF-8.")) end
				steps.now(one.reader.read({ content = content, format = one.format }, function(result)
					if result.is ~= "done" then return told(result) end
					-- Such as a page with a long head.
					if #result.value.value.blocks == 0 and bytes < LONGEST and #part.value == bytes then return read(LONGEST) end
					render(result.value.value)
				end))
			end))
		end
		--: is_function(read, { Number }, {})
		read(way.BEGINS)
		return steps.running
	end, find_block = function(wanted, told)
		return rendered_of(wanted.text, wanted.format, nil, nil, told, function(body, sources, document)
			local count, block = 0, nil --: is(count, Number); is(block, Optional(documents.TextBlock))
			for _, node in ipairs(body.nodes) do
				if node.is == "element" then
					count = count + 1
					if count >= wanted.number and not block then block = first_text(node, sources) end
				else end
			end
			local find = document.find_in_source
			if not find or not block then return told(results.done(nil)) end
			local text, to = block.text, 1
			while to < #text and (text:byte(to + 1) or 0) >= 0x80 and (text:byte(to + 1) or 0) < 0xC0 do to = to + 1 end
			find({ block = block, from_byte = 0, to_byte = to }, function(result)
				if result.is == "done" then told(results.done(result.value.from_byte)) else told(result) end
			end)
		end)
	end, load_picture = function(wanted, told)
		local remote, file = links.loaded(wanted.address), wanted.file
		if not remote and file and formatted.PACKED[wanted.format] then
			local steps = results.steps()
			steps.now(read_packed(file, wanted.format, true, function(result)
				if result.is ~= "done" then return told(result) end
				local one, read = formats.pictures(result.value)[wanted.address], result.value.read_picture
				if not one or not read then return told(results.failed("It isn't in the document.")) end
				steps.now(read(one, function(found)
					if found.is ~= "done" then return told(found) end
					if not is_picture(found.value) then return told(results.failed("Unsupported image format.")) end
					told(results.done(in_memory(tools, found.value)))
				end))
			end))
			return steps.running
		end
		if not web or not remote then return results.later(tools, told, results.failed("It isn't on the web.")) end
		if wanted.is_once and not o.can_change then return results.later(tools, told, results.failed("This device can only view.")) end
		return web.get(remote, path_of(wanted.file), wanted.is_once, function(bytes, why)
			if not bytes then return told(results.failed(why or "It can't be loaded.")) end
			if not is_picture(bytes) then return told(results.failed("Unsupported image format.")) end
			told(results.done(in_memory(tools, bytes)))
		end)
	end } --: is(own, rendered_texts.RenderedTexts)
	if web and o.can_change then own.allow_pictures = function(file, told)
		local path = path_of(file)
		if not path then return results.later(tools, told, results.failed("It isn't a file on the computer.")) end
		web.allow(path, function(why) told(why and results.failed(why) or results.nothing) end)
		return { stop = function() end }
	end end
	return own
end
