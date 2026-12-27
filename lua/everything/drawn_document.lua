-- Draws a Markdown file for everything.ways.document in a window, with lua/pages.
--
--   drawn_document({ tools, colorer, languages, read_picture, path_of, screen }) -> draw(around) -> a Drawn
--     colorer: colors the code. languages(): writing.languages'. read_picture(path, fit, done): done(image, why). path_of(at): of a thing, or nil. screen(): its size in logical pixels, and its density
--     web: nil: nothing is loaded from the web. may(path, address): whether the document at `path` may load a picture. read(address, path, is_once, fit, done) -> a Running: does so. is_once: the person wants it, whatever the rules say
-- Pictures come from files beside the document, or from the web. Where one may not be loaded, a link stands there.
local code_colors = require("ui.code_colors")
local colorers = require("writing.colorer")
local documents = require("documents.document")
local from_document = require("pages.from_document")
local languages = require("writing.languages")
local links = require("everything.links")
local layouts = require("text.layout")
local markdown = require("documents.markdown")
local paints = require("draw.paint")
local page_fonts = require("pages.fonts")
local parts = require("pages.part")
local results = require("results")
local seens = require("everything.seen")
local shown = require("ui.shown")
local viewings = require("pages.viewing")
local way = require("everything.way")
local document_way = require("everything.ways.document")

--: extends(parts.Part, shown.Shown)
--: extends(links.Offer, from_document.Offer)
--: Fit = { width = Number, height = Number }
--: Web = { may = Function({ Optional(String), String }, { Boolean }), read = Function({ String, Optional(String), Boolean, Fit, Function({ Optional(paints.Image), Optional(String) }, {}) }, { results.Running }) }
--: Options = { tools = results.Tools, colorer = colorers.Colorer, languages = Function({}, { List(languages.Language) }), read_picture = Function({ String, Fit, Function({ Optional(paints.Image), Optional(String) }, {}) }, {}), web = Optional(Web), path_of = Function({ String }, { Optional(String) }), screen = Function({}, { parts.Screen }) }

-- The size of usual text, in logical pixels, and what from_document has as the widest column, in heights of the text.
local TEXT, COLUMN = 16, 46
-- The program's words for the fonts of ui.person.
local GENERAL, FIXED, FORMULAS = "sans-serif", "monospace", "math"
-- Longer code stays plain (bytes), and so does what comes after this many blocks of a document.
local LONGEST_CODE, MOST_CODE = 2 ^ 18, 500

local function css(color)
	--: is(color, Number)
	return ("#%06x%02x"):format(color % 2 ^ 24, math.floor(color / 2 ^ 24) % 256)
end

-- Colors for who has nothing for "function.call", but for "function".
local function color_of(colors, name)
	--: is(colors, Map(String, Number)); is(name, String)
	local at = name --: is(at, Optional(String))
	while at do
		local color = colors[at]
		if color then return color end
		at = at:match("^(.*)%.")
	end
	return nil
end
--: is_function(color_of, { Map(String, Number), String }, { Optional(Number) })

return function(o)
	--: is(o, Options)
	local reader = markdown.reader(o.tools, nil)
	return function(around, offer)
		--: is(around, way.Around); is(offer, Function({ String }, {}))
		-- Why pictures from the web couldn't be loaded, by their address.
		local is_once, failures = false, {} --: is(failures, Map(String, String))
		local try_again = function(_) end --: is(try_again, Function({ String }, {}))
		local restyle = function() end
		local person = around.person
		local function style_of(letters)
			--: is(letters, String)
			local lettered = person.lettered
			return letters ~= GENERAL and lettered and lettered(TEXT, letters == FIXED and "fixed" or letters) or person.style(TEXT)
		end
		--: is_function(style_of, { String }, { layouts.Wanted })
		local worn, scale = nil, 1 --: is(worn, Optional(seens.Document))
		local is_closed, code_count, coloring = false, 0, {} --: is(coloring, List(colorers.Colored))
		local function look()
			local now = worn
			if not now then error("nobody has said how the document looks", 0) end
			local colors = code_colors.changed(now.ink)
			local ink, pale, raised = css(now.ink), css(now.pale), css(now.raised)
			return { text = ink, faint = pale, back = "transparent", raised = raised, line = css(now.line), accent = css(now.accent), text_px = style_of(GENERAL).size * now.letters * scale,
				fixed_part = 0.9 * style_of(FIXED).size / style_of(GENERAL).size, families = GENERAL, fixed_families = FIXED, word = ink, number = ink, comment = pale, name = ink, added = css(colors.added), removed = css(colors.removed), marked = raised }
		end
		--: is_function(look, {}, { from_document.Look })
		local function marks(code, told)
			--: is(code, documents.Code); is(told, Function({ List(colorers.Mark) }, {}))
			local language = code.language
			local name = language and languages.called(o.languages(), language:match("^[^%s,{]+") or "")
			if not name or code_count >= MOST_CODE or #code.text > LONGEST_CODE then return end
			code_count = code_count + 1
			local one = o.colorer.open(name.name, function() return code.text end, nil)
			if not one then return end
			coloring[#coloring + 1] = one
			one.ask(0, #code.text, function(all) if not is_closed then told(all) end end)
		end
		--: is_function(marks, { documents.Code, Function({ List(colorers.Mark) }, {}) }, {})
		local function let_go()
			for _, one in ipairs(coloring) do one.close() end
			coloring, code_count = {}, 0
		end
		local function image(address, told)
			--: is(address, String); is(told, results.Told(paints.Image))
			local own, remote, from_web = o.path_of(around.at()), links.loaded(address), o.web
			local path, steps = own and links.path(own, address), results.steps()
			local wide = math.ceil(COLUMN * TEXT * scale * math.max(1, o.screen().density))
			if remote and from_web then
				return from_web.read(remote, own, is_once, { width = wide, height = wide * 4 }, function(found, why)
					if found then return told(results.done(found)) end
					failures[remote] = why or "It can't be read."
					told(results.failed(why or "It can't be read."))
					restyle()
				end)
			end
			if not path then return results.later(o.tools, told, results.failed("It isn't a file.")) end
			o.read_picture(path, { width = wide, height = wide * 4 }, function(found, why)
				if steps.is_stopped() then return end
				if found then told(results.done(found)) else told(results.failed(why or "It can't be read.")) end
			end)
			return steps.running
		end
		--: is(image, viewings.ReadPicture)
		local viewing = viewings.new({ fonts = page_fonts.of_lists(function(families) return style_of(families[1] or GENERAL).fonts end), math_families = { FORMULAS }, look = look,
			is_dark = function() return false end, image = image, highlight = { marks = marks, color = function(name)
				local now = worn
				return now and color_of(code_colors.on(now.ink), name)
			end }, halo = function()
				local halo = worn and worn.halo
				return halo and { color = halo.color, wide = halo.wide } or nil
			end, is_clear = true, colored = function() return nil end, instead = function(address)
				local remote, from_web = links.loaded(address), o.web
				if not remote or not from_web then return nil end
				local offer_of = nil --: is(offer_of, Optional(from_document.Offer))
				local why = failures[remote]
				if why then offer_of = links.failure(remote, why)
				elseif not is_once and not from_web.may(o.path_of(around.at()), remote) then offer_of = links.offer(remote) end
				return offer_of
			end, follow = function(address)
				local offered = links.offered(address)
				if offered then return offer(offered) end
				local again = links.again(address)
				if again then return try_again(again) end
				local follow = around.follow_link
				if follow then follow(address) end
			end })
		local part = parts.new(viewing, { name = function() return around.thing.name end, kept = around.kept, place = "document", ring = 0, screen = o.screen })
		-- Once for all that fail at the same time, and not while it's laid out.
		local is_due = false
		restyle = function()
			if is_due then return end
			is_due = true
			around.timers:after(0, function()
				is_due = false
				if is_closed then return end
				let_go()
				viewing:restyle()
			end)
		end
		try_again = function(address)
			failures[address] = nil
			restyle()
		end
		local document, last = nil, nil --: is(document, Optional(documents.Document)); is(last, Optional(results.Running))
		local own = { shown = part, show = function(text, ready)
			local before = last
			if before then before.stop() end
			last = reader.read({ content = text, format = markdown.FORMAT }, function(result)
				if is_closed then return end
				if result.is == "done" then
					let_go()
					local is_newer = document ~= nil
					document = result.value.value
					viewing:show({ is = "document", document = result.value.value }, is_newer)
				else end
				ready()
			end)
		end, wear = function(document_look, now_scale)
			worn, scale = document_look, now_scale
			part.options.ring = document_look.accent
			let_go()
			viewing:restyle()
		end, ask = function() part:ask() end, high = function(wide, most)
			-- The window has its own width, and what is in it is where that puts it.
			local own, high = viewing.room, 0
			viewing:fit(wide, own.h, own.screen_w, own.screen_h, own.density)
			for _, key in ipairs(viewing:keys()) do
				local piece = viewing:piece(key)
				high = high + (piece and piece.h or 0)
				if high >= most then break end
			end
			viewing:fit(own.w, own.h, own.screen_w, own.screen_h, own.density)
			return high
		end, headings = function()
			local out = {} --: is(out, List(document_way.Heading))
			for i, one in ipairs(viewing:headings()) do out[i] = { level = one.level, name = one.name, id = one.id } end
			return out
		end, go = function(id) part:go(id) end, place = function(told)
			local at, now = around.kept:place("document").key, document
			local block = viewing:block_at(at or viewing:keys()[1] or "")
			local find = now and now.find_in_source
			if not block or not find or block.text == "" then return end
			-- One letter is enough: its mark and the rest are next to it.
			local to = 1
			while to < #block.text and (block.text:byte(to + 1) or 0) >= 0x80 and (block.text:byte(to + 1) or 0) < 0xC0 do to = to + 1 end
			find({ block = block, from_byte = 0, to_byte = to }, function(result)
				if result.is == "done" and now then
					local span = result.value
					told({ from_byte = span.from_byte, to_byte = span.from_byte, text = "" })
				else end
			end)
		end, load = function(once)
			is_once, failures = is_once or once, {}
			let_go()
			viewing:restyle()
		end, close = function()
			is_closed = true
			let_go()
			local reading = last
			if reading then reading.stop() end
			for _, one in ipairs(viewing.waiting) do one.stop() end
		end } --: is(own, document_way.Drawn)
		return own
	end
end
