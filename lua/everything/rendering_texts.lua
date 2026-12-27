-- Renders texts of other devices (everything.rendered_texts) with the reader that windows have.
--
--   rendering_texts({ tools, path_of, web, can_change }) -> a RenderedTexts. tools: of results. path_of(file): where one of the files that the device got is, or nil. can_change: whether the device may change files
--     web: nil: nothing is loaded from the web. may(path, address), get(address, path, is_once, told): as everything.web_loading has it. allow(path, done): all pictures of that file; done(why)
local documents = require("documents.document")
local files = require("files.file")
local from_document = require("pages.from_document")
local html = require("pages.html")
local in_memory = require("files.in_memory")
local links = require("everything.links")
local markdown = require("documents.markdown")
local rendered_texts = require("everything.rendered_texts")
local results = require("results")
local tree = require("pages.tree")


--: Web = { may = Function({ Optional(String), String }, { Boolean }), get = Function({ String, Optional(String), Boolean, Function({ Optional(String), Optional(String) }, {}) }, { results.Running }), allow = Function({ String, Function({ Optional(String) }, {}) }, {}) }
--: Options = { tools = results.Tools, path_of = Function({ files.File }, { Optional(String) }), web = Optional(Web), can_change = Boolean }

-- In bytes. Nothing else is done meanwhile, which is about a second here.
local LONGEST = 4 * 2 ^ 20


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
	return bytes:sub(1, 4) == "RIFF" and bytes:sub(9, 12) == "WEBP" or bytes:sub(5, 8) == "ftyp"
end

return function(o)
	--: is(o, Options)
	local tools, web = o.tools, o.web
	local reader, css = markdown.reader(tools, nil), sheet()
	local function path_of(file)
		--: is(file, Optional(files.File))
		return file and o.path_of(file) or nil
	end
	--: is_function(path_of, { Optional(files.File) }, { Optional(String) })
	-- found(body, sources, document)
	local function rendered_of(text, instead, told, found)
		--: is(text, String); is(instead, Optional(from_document.Instead)); is(told, Function({ results.Trouble }, {})); is(found, Function({ tree.Element, Map(tree.Element, documents.Block), documents.Document }, {}))
		if #text > LONGEST then
			tools.wake(function() told({ is = "failed", why = "This file is too large to format." }) end, tools.now_ms())
			return { stop = function() end }
		end
		return reader.read({ content = text, format = markdown.FORMAT }, function(result)
			if result.is ~= "done" then return told(result) end
			local page, sources = from_document.page(result.value.value, { colored = function() return nil end, instead = instead })
			local body = tree.all(page.root, "body")[1]
			if not body then return told(results.failed("There is nothing in it.")) end
			found(body, sources, result.value.value)
		end)
	end
	--: is_function(rendered_of, { String, Optional(from_document.Instead), Function({ results.Trouble }, {}), Function({ tree.Element, Map(tree.Element, documents.Block), documents.Document }, {}) }, { results.Running })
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
	local own = { read = function(what, told)
		local path = path_of(what.file)
		return rendered_of(what.text, function(address)
			local remote = links.loaded(address)
			if not remote or not web or what.is_once or web.may(path, remote) then return nil end
			local offer = links.offer(remote)
			local own = { says = offer.says, to = o.can_change and offer.to or nil } --: is(own, Optional(from_document.Offer))
			return own
		end, told, function(body)
			body.name, body.attributes.class = "div", "body"
			for _, element in ipairs(tree.all(body, nil)) do
				local at = element.attributes
				if element.name == "img" then at["data-src"], at.src = at.src, nil end
				if at.href and not links.is_followed(at.href) then at.href = nil end
			end
			local rendered = { html = html.written(body), css = css } --: is(rendered, rendered_texts.Rendered)
			told(results.done(rendered))
		end)
	end, find_block = function(wanted, told)
		return rendered_of(wanted.text, nil, told, function(body, sources, document)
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
		local remote = links.loaded(wanted.address)
		if not web or not remote then return results.later(tools, told, results.failed("It isn't on the web.")) end
		if wanted.is_once and not o.can_change then return results.later(tools, told, results.failed("This device can only look.")) end
		return web.get(remote, path_of(wanted.file), wanted.is_once, function(bytes, why)
			if not bytes then return told(results.failed(why or "It can't be loaded.")) end
			if not is_picture(bytes) then return told(results.failed("It isn't a picture of a known kind.")) end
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
