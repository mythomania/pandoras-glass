-- The views (everything.way) that a page has, with what the computer does for them.
--
--   views.new(o, told): told(ways), or told(nil, why), once the computer has said what they need
--     seen, reach: as in in_page.program. file_of(part) -> the files.File of a thing's part. blank: a picture that shows nothing. can_change: this device can change files. has_models: the computer can read 3D models. linked(from, address): where an address leads that is written in the thing at `from`, or nil. view_of(format): the computer's setting for how files of that format open, or nil
local asking = require("in_page.asking")
local browsers = require("web.browser")
local carried = require("web.carried")
local colorers = require("writing.colorer")
local described = require("web.described")
local board_views_carried = require("everything.board_views_carried")
local board_way = require("everything.ways.board")
local derived_views = require("in_page.derived_views")
local document_way = require("everything.ways.document")
local pdf = require("in_page.pdf")
local color_choosers = require("ui.color_chooser")
local fields = require("ui.field")
local folder = require("everything.ways.folder")
local one_playing = require("everything.one_playing")
local open_text = require("everything.open_text")
local opening_boards = require("in_page.opening_boards")
local opening_fonts = require("in_page.opening_fonts")
local contents = require("in_page.contents")
local font_views_carried = require("everything.font_views_carried")
local font_way = require("everything.ways.font")
local opening_models = require("in_page.opening_models")
local opening_pictures = require("in_page.opening_pictures")
local ids = require("boards.ids")
local folder_carried = require("folders.folder_carried")
local languages = require("writing.languages")
local looks = require("ui.looks")
local model_views_carried = require("everything.model_views_carried")
local model_way = require("everything.ways.model")
local links = require("everything.links")
local outlines = require("writing.outlines")
local paints = require("draw.paint")
local also = require("everything.ways.also")
local picture = require("everything.ways.picture")
local pictures = require("in_page.pictures")
local picture_edits_carried = require("everything.picture_edits_carried")
local rendered_texts = require("everything.rendered_texts")
local rendered_texts_carried = require("everything.rendered_texts_carried")
local results = require("results")
local shipped = require("everything.shipped")
local text = require("everything.ways.text")
local text_colors = require("everything.text_colors")
local text_colors_carried = require("everything.text_colors_carried")
local text_helping_carried = require("everything.text_helping_carried")
local thing = require("everything.thing")
local tiles_carried = require("picture.tiles_carried")
local spectrograms_carried = require("sound.spectrograms_carried")
local waveforms_carried = require("sound.waveforms_carried")
local unknown = require("everything.ways.unknown")
local way = require("everything.way")
local files = require("files.file")
local in_page = require("in_page.parts")
local playing = require("in_page.playing")
local playing_here = require("in_page.playing_here")
local reaching = require("everything.reach")
local seens = require("everything.seen")

local M = {}

--: Options = { browser = browsers.Window, parts = in_page.Parts, side = carried.Side, buffers = Function({}, { asking.Buffers }), reach = reaching.Reach, file_of = Function({ thing.Thing }, { files.File }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), blank = paints.Image, can_change = Boolean, has_models = Boolean, linked = Function({ String, String }, { Optional(String) }), view_of = Function({ String }, { Optional(String) }), types = described.Types, now_ms = Function({}, { Number }), log = Function({ String }, {}),
--:   sound = playing_here.Sound }

-- What the computer has under this name, for all who ask for it, once it's there.
local function coming(name, kind, side, log)
	--: is(side, carried.Side); is(log, Function({ String }, {}))
	local there, waiting = nil, {} --: is(there, Optional(T)); is(waiting, List(Function({ T }, {})))
	carried.ask(side, name, "", "reads", nil, kind, function(found)
		if found.is ~= "done" then return log(name .. ": " .. results.why(found)) end
		there = found.value
		for _, told in ipairs(waiting) do told(found.value) end
	end)
	return function(told)
		if there then told(there) else waiting[#waiting + 1] = told end
	end
end
--: is_function(coming, { String, carried.Carried(T), carried.Side, Function({ String }, {}) }, { Function({ Function({ T }, {}) }, {}) })

function M.new(o, told)
	--: is(o, Options); is(told, Function({ Optional(List(way.Way)), String }, {}))
	local parts, side, reach, file_of, seen, log, now_ms = o.parts, o.side, o.reach, o.file_of, o.seen, o.log, o.now_ms
	local colors, helping = coming("colors", text_colors_carried.TextColors(side), side, log), coming("helping", text_helping_carried.TextHelping(side), side, log)
	local function color(what, told)
		local steps = results.steps()
		colors(function(there)
			--: is(there, text_colors.TextColors)
			if not steps.is_stopped() then steps.now(there.read(what, told)) end
		end)
		return steps.running
	end
	--: is(color, in_page.Color)
	-- For writing.outlines, which only asks for all of a text once.
	local outliner = { open = function(language, read)
		local steps = results.steps()
		return { change = function() end, ask = function(_, _, told)
			colors(function(there)
				if steps.is_stopped() then return end
				--: is(there, text_colors.TextColors)
				steps.now(there.outline({ language = language, around = nil, text = read(math.huge) or "" }, function(result)
					if result.is ~= "done" then
						log(results.why(result))
						return
					end
					local names, places, marks = result.value.names, result.value.places, {} --: is(marks, List(colorers.Mark))
					for i = 1, #places - 2, 3 do marks[#marks + 1] = { from_byte = places[i] or 0, to_byte = places[i + 1] or 0, name = names[places[i + 2] or 0] or "" } end
					told(marks, false)
				end))
			end)
		end, close = function() steps.running.stop() end }
	end } --: is(outliner, colorers.Colorer)
	local known_languages = languages.shipped("", "", "")
	local outlined = outlines.languages(known_languages)
	local function help(around, field)
		--: is(around, way.Around); is(field, fields.Field)
		local function now() return seen("data", around.at()) end
		parts.help_with(field, { name = around.thing.name, wants = function() return now().help end, colors = function() return now().panel end, ask = function(act)
			local steps = results.steps()
			helping(function(there) if not steps.is_stopped() then steps.now(act(there)) end end)
			return steps.running
		end })
	end

	carried.ask(side, "tiles", "", "reads", nil, tiles_carried.Tiles(side), function(found)
		if found.is ~= "done" then return told(nil, results.why(found)) end
		local ways = {} --: is(ways, List(way.Way))
		local folder_kind, checkers = folder_carried.Folder(side), {} --: is(checkers, Map(String, paints.Image))
		local palette = {} --: is(palette, List(color_choosers.Named))
		for _, one in ipairs(shipped.palette) do palette[#palette + 1] = { label = one.label, color = one.color } end
		local all_pictures = pictures.new({ browser = o.browser, tiles = found.value, bytes = parts.bytes, side = side })
		ways[#ways + 1] = folder({ blank = o.blank }, playing_here.new(o.browser, o.types, o.sound, { waveforms = coming("waveforms", waveforms_carried.Waveforms(side), side, log), file_of = file_of }), one_playing.new())
		-- Before pictures, for which the computer is asked about every file that isn't a text.
		ways[#ways + 1] = font_way.new(opening_fonts({ fonts = coming("fonts", font_views_carried.FontViews(side), side, log), file_of = file_of, address_of = function(part) return contents.address(o.browser, part, "font/sfnt") end, specimen = parts.font_specimen, picture_of = parts.picture_of,
			ink = function() return seen(nil, nil, nil).document.ink end }), nil)
		local picture_way = picture({ -- The ids of pages need no bytes.
			draw = o.can_change and { palette = palette, new_id = function() return ids(function() return "" end) end } or nil, opener = opening_pictures({ browser = o.browser, all = all_pictures, bytes = parts.bytes, picture_at = parts.picture_at, side = side, file_of = file_of, edits = o.can_change and coming("edits", picture_edits_carried.PictureEdits(side), side, log) or nil, folder_at = function(at, told)
			reach.find(at, function(there)
				if there.is == "done" then told(folder_kind.read(there.value.value), "") else told(nil, results.why(there)) end
			end)
		end }), checkers = function(one, other)
			local key = one .. " " .. other
			local known = checkers[key]
			if not known then
				local square = '<path d="M0 0h32v32H0zM32 32h32v32H32z" fill="' .. looks.hex(one) .. '"/>'
				known = parts.picture_of('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path fill="' .. looks.hex(other) .. '" d="M0 0h64v64H0z"/>' .. square .. "</svg>", 64, 64)
				checkers[key] = known
			end
			return known
		end })
		local documents = coming("documents", rendered_texts_carried.RenderedTexts(side), side, log)
		local derived = derived_views.new({ documents = documents, file_of = file_of, after = function(ms, run) o.browser.setTimeout(run, ms) end })
		-- The Way for documents, once it's there.
		local open_derived = {} --: is(open_derived, Map(String, Function({ way.Around, Function({ Optional(way.View) }, {}) }, {})))
		local function derived_other(format, as, action, endings, cant)
			--: is(format, String); is(as, String); is(action, String); is(endings, Set(String)); is(cant, String)
			return derived.other({ format = format, as = as, action = action, endings = endings, cant = cant, open = function(around, hear)
				local open = open_derived[format]
				if open then open(around, hear) else hear(nil) end
			end, first = function() return o.view_of(format) == as end })
		end
		--: is_function(derived_other, { String, String, String, Set(String), String }, { also.Other })
		local card = derived_other("character_card", "card", "as_card", { png = true, apng = true, json = true }, "Can't show the file as a card: no character card.")
		local chat = derived_other("sillytavern_chat", "chat", "as_chat", { jsonl = true }, "Can't show the file as a chat: it can't be read.")
		local text_way = text({ language = o.browser.navigator.language, languages = known_languages, outliner = outliner, outlined = function() return outlined end, colorer = parts.colorer(color) }, help)
		ways[#ways + 1] = derived.ahead(also.new(picture_way, { others = { also.text(text_way), card }, back = "as_picture" }), { png = true, apng = true })
		ways[#ways + 1] = playing.new(o.browser, parts.put_there, { spectrograms = coming("spectrograms", spectrograms_carried.Spectrograms(side), side, log), file_of = file_of, bytes = parts.bytes })
		local model_buffers = o.buffers()
		if o.has_models then ways[#ways + 1] = model_way.new({ now_ms = now_ms, opener = opening_models({ browser = o.browser, buffers = model_buffers, file_of = file_of, canvas_shown = parts.canvas_shown, picture_at = parts.picture_at, models = coming("models", model_views_carried.ModelViews(model_buffers.side), model_buffers.side, log) }) }) end
		ways[#ways + 1] = board_way.new({ text = text_way, view_of = o.view_of, opener = opening_boards({ palette = palette, boards = coming("boards", board_views_carried.BoardViews(side), side, log), side = side, image_of = parts.image_of, let_go = parts.let_go, browser = o.browser, file_of = function(one)
			local part = thing.part(o.types, one, "files.file.File")
			return part and file_of(part) or nil
		end }), above = function(at)
			local folder = thing.place_of(at)
			return folder
		end })
		local function file_at(at, told)
			--: is(at, String); is(told, Function({ Optional(files.File) }, {}))
			reach.find(at, function(there)
				local one = there.is == "done" and thing.read(o.types, there.value.type, there.value.value) or nil
				local part = one and thing.part(o.types, one, "files.file.File")
				told(part and file_of(part) or nil)
			end)
		end
		--: is(file_at, in_page.FileAt)
		-- What is loaded from the web for all files is up to the computer's own settings.
		local web = { is_general = false, has_file = function(_) return true end, has_own = function(_) return false end, forget = function(_, done) done(nil) end, allow = function(at, _, _, done)
			file_at(at, function(file)
				documents(function(there)
					--: is(there, rendered_texts.RenderedTexts)
					local allow = there.allow_pictures
					if not file or not allow then return done("This can't be remembered for this file.") end
					allow(file, function(result)
						--: is(result, results.Result(results.Nothing))
						if result.is == "done" then done(nil) else done(results.why(result)) end
					end)
				end)
			end)
		end } --: is(web, document_way.Web)
		local drawing = parts.drawing_documents({ documents = documents, file_at = file_at, file_of = file_of, color = color, pictures = all_pictures, language_of = function(name)
			local one = languages.called(known_languages, name)
			return one and one.name or nil
		end, picture_at = function(from, address, told)
			local at = not links.is_web(address) and o.linked(from, address) or nil
			if at then file_at(at, told) else told(nil) end
		end })
		local function documents_as(format)
			--: is(format, Optional(String))
			return document_way.new({ text = text_way, view_of = o.view_of, web = o.can_change and web or nil, drawing = drawing, format = format })
		end
		--: is_function(documents_as, { Optional(String) }, { way.Way })
		ways[#ways + 1] = documents_as(nil)
		for _, format in ipairs({ "character_card", "sillytavern_chat" }) do open_derived[format] = documents_as(format).open end
		ways[#ways + 1] = pdf.new(o.browser, parts.framed_pdf, o.types)
		-- A chat that is too large to be shown as text.
		local large_chat = { id = "document", shows = "files.file.File", open = function(around, hear)
			local size = around.part.value.size_bytes
			if type(size) ~= "number" or size <= open_text.MOST_BYTES then return hear(nil) end
			chat.offers(around, "", function(is) if is then chat.open(around, hear) else hear(nil) end end)
		end, small = nil } --: is(large_chat, way.Way)
		ways[#ways + 1] = derived.ahead(large_chat, { jsonl = true })
		ways[#ways + 1] = derived.ahead(also.new(text_way, { others = { card, chat }, back = "as_text" }), { json = true, jsonl = true })
		ways[#ways + 1] = unknown()
		told(ways, "")
	end)
end
--: is_function(M.new, { Options, Function({ Optional(List(way.Way)), String }, {}) }, {})

return M
