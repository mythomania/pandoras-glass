-- The layers of appearance settings, each overriding the previous ones, and the resulting look for each thing (everything.seen).
--
--   layers.read(text, faults) -> Layers, or an error if the text isn't valid. Invalid values are added to faults and ignored. layers.read_partial(value, where, faults): reads a single Partial
--   layers.none(), layers.empty(): without any settings. layers.lay(under, over): merges two. layers.TOGETHER: the parts that a single opacity value applies to. layers.SIZES: the allowed ranges
--   layers.new(first) -> Look. first: a Layers with a value for everything
--     set(layers), own(): the user's layers. blurs(whether), by_desktop(is_dark): the desktop's capabilities and theme. redress(): something else that the looks depend on has changed, such as the setting `still`. is_dark() -> whether the dark colors are used
--     seen(type, key) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. Whoever calls it while drawing is notified when it changes
--
-- The file is JSON, and all fields are optional. Later ones override earlier ones:
--   { "views": { "json": "tree" or "text", "csv": "table" or "text", … }, "schemas": Schemas, "graphics_card": "none", "auto" or a PCI id (linux.card), "color_notation": an id of colors.notation, "preview_drops_mb": a number, "jpeg_quality": 1 to 100 for edited JPEG pictures, nil: as the file has it, "model_limits": { "memory_mb", "read_seconds": of the process that reads a 3D model; "geometry_mb": the most of a model's geometry that is drawn; "draw_seconds": the longest that one picture of a model may take; "texture_side": the most pixels along the longer side of a picture on a model; "textures_mb": the most that all pictures on a model take }, "as": "dark" or "light", "all": Partial, "light": Partial, "dark": Partial, "types": { "picture": Partial, … }, "things": { a path: Partial } }
-- Schemas: { "on": true or false, "formats": { "yaml": false, … }, "files": { a pattern: the address or path of a schema, or "none" }, "sites": { a host: true } }
-- Partial:
--   "colors": { "paper": "#ffffff", "ink", "pale", "line", "accent" }
--   "opacity": 0 to 1 for everything, or { "window", "finder", "menu", "marking", "panel", "small", "line" }. marking: the marking menu, by default like menus, but at least 0.9. panel: what opens over a window's content, by default like the marking menu. small: items in a folder, by default like the window. line: edges
--   "backdrop": what is done to what lies behind a surface (backdrop.effects): { "window", "finder", "menu", "marking", "panel" }, each a list of effects such as { "kind": "blur", "radius": 16 }, or one list for all. docs/backdrop.md
--   "blur": true: a usual blur for all of these, false: nothing; `backdrop` beside it counts more. Default for both: windows are blurred if the desktop can, unless letters have no background
--   "contrast": { "plain", "blurred" }: letters get an outline if their contrast could be below this
--   "outline": the strength of that outline, 0: none
--   "letters", "round", "space": size factors
--   "through": whether clicks on empty space go to the window behind
--   "sort", "filter", "layout": how folders are sorted, what they show at first, and whether as tiles or as a list (everything.arranging)
--   "help": { "problems", "completion", "explanations" }: true or false: what is shown by itself while typing (ui.field_help)
--   "controls": { "actions", "more", "tools", … }: false: this isn't shown beside windows. CONTROLS has all names
--   "model": how 3D models are shown, each a number: "light", "around": how strong the light and the light from around are, 1 as usual.
--     "light_side", "light_height": where the light comes from, in degrees: to the right of the front of the scene (its +z axis), seen from above, and above the ground.
--     "field": the angle of view of the free camera, in degrees. "file_camera": true (usual): a model opens at the first camera of its file, false: at the free one.
--     "smooth": how many times as large it is drawn in each direction, so that edges are smooth: 1 (not at all), 2 (usual) or 3
--   "crop": { "outside": how much what is left out is covered with the color "mask", 0 to 1; "outline": the width of the line around what is kept, relative to a normal one }
--   "editor": { "line_numbers", "wrap", "changed_lines", "indent_guides", "whitespace", "same_word", "position", "position_always" }: true or false. One that isn't set depends on the text (everything.open_text)
--   "behind": what is behind a transparent picture: "nothing", "color", "checkerboard", or another picture: { "file": its path, "mode": how it fills the window (ui.filling), usually "cover", "scale": 1 for its own size, "insets": as below }
--   "picture": { "mode": how a picture fills its window (ui.filling), usually "fit"; "insets": how many of its pixels belong to the edges of a nine-patch: [top, right, bottom, left], or one number for all }
--   "font", "code_font": { "family": a name or a path, "fallback": [the same, …], "size": 0.5 to 4, "weight": 1 to 1000, "features": { "ss01": 1 }, "axes": { "opsz": 20 } }. docs/fonts.md
-- What doesn't belong to a thing, such as search and menus, has the type "interface".
local changes = require("things.changes")
local choices = require("text.font_choice")
local effects = require("backdrop.effects")
local filling = require("ui.filling")
local json = require("web.json")
local kinds = require("backdrop.kind")
local looks = require("ui.looks")
local schema_settings = require("data.schema_settings")
local notations = require("colors.notation")
local seens = require("everything.seen")

local M = {}

-- The most that preview_drops_mb can be: this much is held in memory while something is dragged.
local MOST_PREVIEW_MB = 512
-- The least and the most that each of model_limits can be.
local MODEL_LIMITS = { memory_mb = { 16, 16384 }, read_seconds = { 1, 3600 }, geometry_mb = { 1, 16384 }, draw_seconds = { 1, 600 }, texture_side = { 1, 8192 }, textures_mb = { 1, 16384 } } --: is(MODEL_LIMITS, Map(String, List(Number)))

--: local Json = json.Json
-- model: file_camera is 1 or 0 here.
-- behind: also "picture", which `background` describes
-- backdrop: by surface; "": for all that aren't there
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), background = Optional(seens.Background), picture_mode = Optional(String), insets = Optional(List(Number)), backdrop = Map(String, List(kinds.Effect)), blur = Optional(Boolean), through = Optional(Boolean), sort = Optional(Map(String, String)), filter = Optional(Map(String, String)), layout = Optional(Map(String, String)), help = Map(String, Boolean), font = Optional(choices.Choice), code_font = Optional(choices.Choice), editor = Map(String, Boolean), controls = Map(String, Boolean), crop = Map(String, Number), model = Map(String, Number) }
--: Layers = { views = Map(String, String), schemas = schema_settings.Settings, graphics_card = Optional(String), color_notation = Optional(String), preview_drops_mb = Optional(Number), jpeg_quality = Optional(Number), model_limits = Optional(Map(String, Number)), as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Look = { set = Function({ Layers }, {}), own = Function({}, { Layers }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), can_blur = Function({}, { Boolean }), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}) }

local COLORS = { mask = true, paper = true, ink = true, pale = true, line = true, accent = true } --: is(COLORS, Set(String))
local PLACES = { window = true, finder = true, menu = true, marking = true, panel = true, small = true, line = true } --: is(PLACES, Set(String))
-- The parts that a single opacity value applies to.
local TOGETHER = { "window", "finder", "menu" } --: is(TOGETHER, List(String))
local SURE = { plain = true, blurred = true } --: is(SURE, Set(String))
-- The allowed ranges.
local SIZES = { letters = { 0.5, 4 }, round = { 0, 4 }, space = { 0, 4 }, outline = { 0, 4 } } --: is(SIZES, Map(String, List(Number)))
local HELP = { problems = true, completion = true, explanations = true } --: is(HELP, Set(String))
local EDITOR = { line_numbers = true, wrap = true, changed_lines = true, indent_guides = true, whitespace = true, same_word = true, position = true, position_always = true } --: is(EDITOR, Set(String))
local MOST_INSET = 65535
local BEHIND = { nothing = true, color = true, checkerboard = true } --: is(BEHIND, Set(String))

-- What can stand beside a window (everything.shipped has where), except for what is said and typed there.
M.CONTROLS = { "name", "handle", "copy_path", "info", "actions", "more", "tools", "changes", "player", "speed", "sound_track", "subtitles", "filter", "filter_rows", "sort", "layout" } --: is(M.CONTROLS, List(String))
local CONTROLS = {} --: is(CONTROLS, Set(String))
for _, one in ipairs(M.CONTROLS) do CONTROLS[one] = true end
local MODEL = { light = { 0, 10 }, around = { 0, 10 }, light_side = { -180, 180 }, light_height = { -90, 90 }, field = { 1, 170 }, file_camera = { 0, 1 }, smooth = { 1, 3 } } --: is(MODEL, Map(String, List(Number)))
local CROP = { outside = { 0, 1 }, outline = { 0, 4 } } --: is(CROP, Map(String, List(Number)))

M.TOGETHER, M.SIZES = TOGETHER, SIZES

local function none() return { colors = {}, opacity = {}, contrast = {}, sizes = {}, behind = nil, backdrop = {}, blur = nil, through = nil, sort = nil, filter = nil, layout = nil, help = {}, font = nil, code_font = nil, editor = {}, controls = {}, crop = {}, model = {}, picture_mode = nil, insets = nil, background = nil } end
--: is_function(none, {}, { Partial })
M.none = none

local function fields_of(value, where, faults)
	--: is(value, Json); is(where, String); is(faults, List(String))
	if type(value) == "table" and value.is == "object" then return value.fields end
	faults[#faults + 1] = where .. " must be an object in braces"
	return {}
end
--: is_function(fields_of, { Json, String, List(String) }, { Map(String, Json) })

-- Invalid values are added to faults and ignored.
local function read_partial(value, where, faults)
	--: is(value, Optional(Json)); is(where, String); is(faults, List(String))
	local out = none()
	if value == nil then return out end
	local fields = fields_of(value, where, faults)
	local function wrong(what)
		--: is(what, String)
		faults[#faults + 1] = what
	end
	local function number(one, name, least, most)
		--: is(one, Optional(Json)); is(name, String); is(least, Number); is(most, Number)
		if type(one) == "number" and one >= least and one <= most then return one end
		wrong(where .. ": " .. name .. " must be a number from " .. least .. " to " .. most)
		return nil
	end
	--: is_function(number, { Optional(Json), String, Number, Number }, { Optional(Number) })
	local function each(name, known, into, least, most)
		--: is(name, String); is(known, Set(String)); is(into, Map(String, Number)); is(least, Number); is(most, Number)
		local given = fields[name]
		if given == nil then return end
		for key, one in pairs(fields_of(given, where .. ": " .. name, faults)) do
			if known[key] then into[key] = number(one, name .. " of " .. key, least, most) else wrong(("%s: unknown name in %s: “%s”"):format(where, name, key)) end
		end
	end
	local colors = fields.colors
	if colors ~= nil then
		for key, one in pairs(fields_of(colors, where .. ": colors", faults)) do
			local digits = type(one) == "string" and one:match("^#(%x%x%x%x%x%x)$")
			if not COLORS[key] then wrong(("%s: unknown color “%s”"):format(where, key))
			elseif digits then out.colors[key] = looks.of_hex(digits)
			else wrong(("%s: the color %s must be written like #1d2127"):format(where, key)) end
		end
	end
	local clear = fields.opacity
	if type(clear) == "number" then
		local one = number(clear, "opacity", 0, 1)
		for _, name in ipairs(TOGETHER) do out.opacity[name] = one end
	else each("opacity", PLACES, out.opacity, 0, 1) end
	each("contrast", SURE, out.contrast, 1, 21)
	local blur = fields.blur
	if blur ~= nil then
		if type(blur) == "boolean" then out.blur = blur else wrong(where .. ": blur must be true or false") end
	end
	local backdrop = fields.backdrop
	if backdrop ~= nil then
		local surfaces = {} --: is(surfaces, Set(String))
		for _, name in ipairs(effects.SURFACES) do surfaces[name] = true end
		local function list_of(name, one)
			--: is(name, String); is(one, Json)
			out.backdrop[name] = effects.read(one, function(why) wrong(where .. ": backdrop" .. (name ~= "" and " of " .. name or "") .. ": " .. why) end)
		end
		if type(backdrop) == "table" and backdrop.is == "list" then list_of("", backdrop)
		else
			for name, one in pairs(fields_of(backdrop, where .. ": backdrop", faults)) do
				if surfaces[name] then list_of(name, one) else wrong(("%s: unknown name in backdrop: “%s”"):format(where, name)) end
			end
		end
	end
	local through = fields.through
	if through ~= nil then
		if type(through) == "boolean" then out.through = through else wrong(where .. ": through must be true or false") end
	end
	local function words(name)
		--: is(name, String)
		local given = fields[name]
		if given == nil then return nil end
		local all = {} --: is(all, Map(String, String))
		for key, one in pairs(fields_of(given, where .. ": " .. name, faults)) do
			if type(one) == "string" then all[key] = one else wrong(("%s: %s of %s must be a text"):format(where, key, name)) end
		end
		return all
	end
	--: is_function(words, { String }, { Optional(Map(String, String)) })
	out.sort, out.filter, out.layout = words("sort"), words("filter"), words("layout")
	-- Tags of OpenType: four characters each.
	local function tagged(of, name, given, least, most)
		--: is(of, String); is(name, String); is(given, Optional(Json)); is(least, Number); is(most, Number)
		local all = {} --: is(all, Map(String, Number))
		if given == nil then return all end
		for tag, one in pairs(fields_of(given, where .. ": " .. name .. " of " .. of, faults)) do
			if not tag:find("^[ -~][ -~][ -~][ -~]$") then wrong(("%s: %s of %s: “%s” must have four letters"):format(where, name, of, tag))
			elseif type(one) == "boolean" and name == "features" then all[tag] = one and 1 or 0
			else all[tag] = number(one, tag, least, most) end
		end
		return all
	end
	--: is_function(tagged, { String, String, Optional(Json), Number, Number }, { Map(String, Number) })
	local function font(of)
		--: is(of, String)
		local given = fields[of]
		if given == nil then return nil end
		local out_ = choices.none()
		local own = fields_of(given, where .. ": " .. of, faults)
		local family, fallback = own.family, own.fallback
		if type(family) == "string" and family ~= "" then out_.family = family elseif family ~= nil then wrong(("%s: family of %s must be the name of a font or the path of its file"):format(where, of)) end
		if type(fallback) == "table" and fallback.is == "list" then
			local all = {} --: is(all, List(String))
			for _, one in ipairs(fallback.items) do if type(one) == "string" and one ~= "" then all[#all + 1] = one else wrong(("%s: fallback of %s must be a list of names or paths"):format(where, of)) end end
			out_.fallback = all
		elseif fallback ~= nil then wrong(("%s: fallback of %s must be a list of names or paths"):format(where, of)) end
		if own.size ~= nil then out_.size = number(own.size, "size of " .. of, 0.5, 4) end
		if own.weight ~= nil then out_.weight = number(own.weight, "weight of " .. of, 1, 1000) end
		out_.features, out_.axes = tagged(of, "features", own.features, 0, 65535), tagged(of, "axes", own.axes, -32768, 32767)
		for name in pairs(own) do if name ~= "family" and name ~= "fallback" and name ~= "size" and name ~= "weight" and name ~= "features" and name ~= "axes" then wrong(("%s: unknown name in %s: “%s”"):format(where, of, name)) end end
		return not choices.is_none(out_) and out_ or nil
	end
	--: is_function(font, { String }, { Optional(choices.Choice) })
	out.font, out.code_font = font("font"), font("code_font")
	for name, there in pairs({ help = { names = HELP, into = out.help }, editor = { names = EDITOR, into = out.editor }, controls = { names = CONTROLS, into = out.controls } }) do
		local given = fields[name]
		if given ~= nil then
			for key, one in pairs(fields_of(given, where .. ": " .. name, faults)) do
				if not there.names[key] then wrong(("%s: unknown name in %s: “%s”"):format(where, name, key))
				elseif type(one) == "boolean" then there.into[key] = one else wrong(("%s: %s of %s must be true or false"):format(where, key, name)) end
			end
		end
	end
	local model = fields.model
	if model ~= nil then
		for key, one in pairs(fields_of(model, where .. ": model", faults)) do
			local size = MODEL[key]
			if key == "file_camera" then
				if type(one) == "boolean" then out.model[key] = one and 1 or 0 else wrong(where .. ": file_camera of model must be true or false") end
			elseif size then out.model[key] = number(one, key .. " of model", size[1] or 0, size[2] or 0) else wrong(("%s: unknown name in model: “%s”"):format(where, key)) end
		end
	end
	local crop = fields.crop
	if crop ~= nil then
		for key, one in pairs(fields_of(crop, where .. ": crop", faults)) do
			local size = CROP[key]
			if size then out.crop[key] = number(one, key .. " of crop", size[1] or 0, size[2] or 0) else wrong(("%s: unknown name in crop: “%s”"):format(where, key)) end
		end
	end
	local function insets(of, one)
		--: is(of, String); is(one, Optional(Json))
		if one == nil then return nil end
		if type(one) == "number" then
			local all = number(one, "insets of " .. of, 0, MOST_INSET)
			return all and { all, all, all, all } or nil
		end
		local out_ = {} --: is(out_, List(Number))
		local items = type(one) == "table" and one.is == "list" and one.items or nil
		for _, side in ipairs(items or {}) do out_[#out_ + 1] = number(side, "insets of " .. of, 0, MOST_INSET) end
		if #out_ == 4 then return out_ end
		wrong(where .. ": insets of " .. of .. " must be a number, or four: top, right, bottom and left")
		return nil
	end
	--: is_function(insets, { String, Optional(Json) }, { Optional(List(Number)) })
	local function mode(of, one)
		--: is(of, String); is(one, Optional(Json))
		if type(one) == "string" and filling.is_mode(one) then return one end
		if one ~= nil then wrong(where .. ": mode of " .. of .. " must be one of " .. table.concat(filling.MODES, ", ")) end
		return nil
	end
	--: is_function(mode, { String, Optional(Json) }, { Optional(String) })
	local picture = fields.picture
	if picture ~= nil then
		local own = fields_of(picture, where .. ": picture", faults)
		out.picture_mode, out.insets = mode("picture", own.mode), insets("picture", own.insets)
		for key in pairs(own) do if key ~= "mode" and key ~= "insets" then wrong(("%s: unknown name in picture: “%s”"):format(where, key)) end end
	end
	local behind = fields.behind
	if type(behind) == "string" and BEHIND[behind] then out.behind = behind
	elseif type(behind) == "table" and behind.is == "object" then
		local own = behind.fields
		local file = own.file
		if type(file) == "string" and file ~= "" then
			local background = { file = file, mode = mode("behind", own.mode) or "cover", scale = own.scale ~= nil and number(own.scale, "scale of behind", 1 / 64, 32) or 1, insets = insets("behind", own.insets) } --: is(background, seens.Background)
			out.behind, out.background = "picture", background
		else wrong(where .. ": behind needs the file of a picture") end
		for key in pairs(own) do if key ~= "file" and key ~= "mode" and key ~= "scale" and key ~= "insets" then wrong(("%s: unknown name in behind: “%s”"):format(where, key)) end end
	elseif behind ~= nil then wrong(where .. ": behind must be \"nothing\", \"color\", \"checkerboard\", or an object with the file of a picture") end
	for name, one in pairs(fields) do
		local size = SIZES[name]
		if size then out.sizes[name] = number(one, name, size[1] or 0, size[2] or 0)
		elseif name ~= "colors" and name ~= "opacity" and name ~= "contrast" and name ~= "behind" and name ~= "blur" and name ~= "backdrop" and name ~= "through" and name ~= "sort" and name ~= "filter" and name ~= "layout" and name ~= "help" and name ~= "font" and name ~= "code_font" and name ~= "editor" and name ~= "controls" and name ~= "crop" and name ~= "model" and name ~= "picture" then wrong(("%s: unknown setting “%s”"):format(where, name)) end
	end
	return out
end
--: is_function(read_partial, { Optional(Json), String, List(String) }, { Partial })

-- Raises an error if the text isn't valid.
local function read_layers(text, faults)
	--: is(text, String); is(faults, List(String))
	if not json.is_utf8(text) then error("it isn't valid UTF-8", 0) end
	local value, why = json.read(text)
	if value == nil then error(why or "it isn't valid JSON", 0) end
	local fields = fields_of(value, "look.json", faults)
	local out = { views = {}, schemas = schema_settings.none(), graphics_card = nil, color_notation = nil, as = nil, all = read_partial(fields.all, "all", faults), light = read_partial(fields.light, "light", faults), dark = read_partial(fields.dark, "dark", faults), types = {}, things = {} } --: is(out, Layers)
	local as, types, things, views = fields.as, fields.types, fields.things, fields.views
	if views ~= nil then for name, one in pairs(fields_of(views, "views", faults)) do
		local usual = (name == "csv" or name == "tsv") and "table" or "tree"
		if type(one) == "string" and (one == usual or one == "text") then out.views[name] = one else faults[#faults + 1] = ("views: %s must be \"%s\" or \"text\""):format(name, usual) end
	end end
	local own = fields.schemas
	if own ~= nil then
		local given = fields_of(own, "schemas", faults)
		for name, one in pairs(given) do
			if name == "on" and type(one) == "boolean" then out.schemas.is_on = one
			elseif name == "on" then faults[#faults + 1] = "schemas.on must be true or false"
			elseif name == "formats" or name == "sites" then
				for key, so in pairs(fields_of(one, "schemas." .. name, faults)) do
					if type(so) ~= "boolean" then faults[#faults + 1] = ("schemas.%s: %s must be true or false"):format(name, key)
					elseif name == "sites" then out.schemas.sites[key] = so or nil else out.schemas.off[key] = not so or nil end
				end
			elseif name == "files" then
				for pattern, address in pairs(fields_of(one, "schemas.files", faults)) do
					if type(address) == "string" then out.schemas.files[#out.schemas.files + 1] = { pattern = pattern, address = address } else faults[#faults + 1] = ("schemas.files: %s must be an address, a path or \"none\""):format(pattern) end
				end
				table.sort(out.schemas.files, function(a, b) return a.pattern < b.pattern end)
			else faults[#faults + 1] = ("schemas: unknown setting “%s”"):format(name) end
		end
	end
	if type(as) == "string" and (as == "dark" or as == "light") then out.as = as elseif as ~= nil then faults[#faults + 1] = "as must be \"dark\" or \"light\"" end
	local card = fields.graphics_card
	if type(card) == "string" and (card == "none" or card == "auto" or card:find("^%x%x%x%x:%x%x%x%x$")) then out.graphics_card = card elseif card ~= nil then faults[#faults + 1] = "graphics_card must be \"none\", \"auto\" or a PCI ID such as \"1002:744c\"" end
	local notation = fields.color_notation
	if type(notation) == "string" and notations.by_id(notation).id == notation then out.color_notation = notation elseif notation ~= nil then
		local ids = {} --: is(ids, List(String))
		for i, one in ipairs(notations.all) do ids[i] = one.id end
		faults[#faults + 1] = "color_notation must be one of: " .. table.concat(ids, ", ")
	end
	local limits = fields.model_limits
	if limits ~= nil then
		local all = {} --: is(all, Map(String, Number))
		for key, one in pairs(fields_of(limits, "model_limits", faults)) do
			local size = MODEL_LIMITS[key]
			local least, largest = size and size[1] or 0, size and size[2] or 0
			if not size then faults[#faults + 1] = ("unknown name in model_limits: “%s”"):format(key)
			elseif type(one) == "number" and one >= least and one <= largest then all[key] = one
			else faults[#faults + 1] = ("%s of model_limits must be a number from %d to %d"):format(key, least, largest) end
		end
		out.model_limits = all
	end
	local most = fields.preview_drops_mb
	if type(most) == "number" and most >= 0 and most <= MOST_PREVIEW_MB then out.preview_drops_mb = most elseif most ~= nil then faults[#faults + 1] = "preview_drops_mb must be between 0 and " .. MOST_PREVIEW_MB end
	local quality = fields.jpeg_quality
	if type(quality) == "number" and quality >= 1 and quality <= 100 and quality % 1 == 0 then out.jpeg_quality = quality elseif quality ~= nil then faults[#faults + 1] = "jpeg_quality must be a whole number from 1 to 100" end
	if types ~= nil then for name, one in pairs(fields_of(types, "types", faults)) do out.types[name] = read_partial(one, name, faults) end end
	if things ~= nil then for name, one in pairs(fields_of(things, "things", faults)) do out.things[name] = read_partial(one, name, faults) end end
	for name in pairs(fields) do
		if name ~= "views" and name ~= "schemas" and name ~= "graphics_card" and name ~= "color_notation" and name ~= "preview_drops_mb" and name ~= "jpeg_quality" and name ~= "model_limits" and name ~= "as" and name ~= "all" and name ~= "light" and name ~= "dark" and name ~= "types" and name ~= "things" then faults[#faults + 1] = ("unknown setting “%s”"):format(name) end
	end
	table.sort(faults)
	return out
end
--: is_function(read_layers, { String, List(String) }, { Layers })

local function lay(under, over)
	--: is(under, Partial); is(over, Optional(Partial))
	if not over then return end
	for name, one in pairs(over.colors) do under.colors[name] = one end
	if over.opacity.window then under.opacity.small = nil end
	for name, one in pairs(over.opacity) do under.opacity[name] = one end
	for name, one in pairs(over.contrast) do under.contrast[name] = one end
	for name, one in pairs(over.sizes) do under.sizes[name] = one end
	for name, one in pairs(over.help) do under.help[name] = one end
	for name, one in pairs(over.editor) do under.editor[name] = one end
	for name, one in pairs(over.controls) do under.controls[name] = one end
	for name, one in pairs(over.crop) do under.crop[name] = one end
	for name, one in pairs(over.model) do under.model[name] = one end
	if over.behind then under.behind, under.background = over.behind, over.background end
	under.picture_mode, under.insets = over.picture_mode or under.picture_mode, over.insets or under.insets
	-- Afterwards `backdrop` has what `blur` says as well.
	local whole = over.backdrop[""] --: is(whole, Optional(List(kinds.Effect)))
	if not whole and over.blur ~= nil then whole = over.blur and effects.usual() or {} end
	if whole then under.backdrop = { window = whole, finder = whole, menu = whole } end
	for name, one in pairs(over.backdrop) do if name ~= "" then under.backdrop[name] = one end end
	if over.blur ~= nil then under.blur = over.blur end
	if over.through ~= nil then under.through = over.through end
	under.sort, under.filter, under.layout = over.sort or under.sort, over.filter or under.filter, over.layout or under.layout
	under.font, under.code_font = choices.over(under.font, over.font), choices.over(under.code_font, over.code_font)
end
--: is_function(lay, { Partial, Optional(Partial) }, {})

local function empty() return { views = {}, schemas = schema_settings.none(), graphics_card = nil, color_notation = nil, as = nil, all = none(), light = none(), dark = none(), types = {}, things = {} } end
--: is_function(empty, {}, { Layers })

M.empty, M.lay, M.read, M.read_partial = empty, lay, read_layers, read_partial

function M.new(first)
	--: is(first, Layers)
	local noted, own, known, is_blurred, wants_dark = changes.new(), empty(), {}, false, false
	--: is(own, Layers); is(known, Map(String, seens.Seen))
	local function other()
		known = {}
		noted:wrote("")
	end
	local function is_dark()
		noted:read("")
		local as = own.as or first.as
		if as then return as == "dark" end
		return wants_dark
	end
	--: is_function(is_dark, {}, { Boolean })
	-- Only things with their own settings get their own look.
	local function seen(type_name, key, least)
		--: is(type_name, Optional(String)); is(key, Optional(String)); is(least, Optional(Number))
		noted:read("")
		local at = (type_name or "") .. "\0" .. (key and own.things[key] and key or "") .. (least and "\0" .. least or "")
		local before = known[at]
		if before then return before end
		local all, shade = none(), is_dark()
		for _, layers in ipairs({ first, own }) do
			lay(all, layers.all)
			lay(all, shade and layers.dark or layers.light)
			lay(all, layers.types[type_name or "interface"])
			lay(all, layers.things[key or ""])
		end
		if least and (all.opacity.window or 1) < least then all.opacity.window = least end
		local new = seens.new({ colors = all.colors, opacity = all.opacity, contrast = all.contrast, sizes = all.sizes, behind = all.behind or "color", background = all.background, picture_mode = all.picture_mode or "fit", insets = all.insets, backdrop = all.backdrop, through = all.through == true, sort = all.sort or {}, filter = all.filter or {}, layout = all.layout or {}, help = all.help, font = all.font, code_font = all.code_font, editor = all.editor, controls = all.controls, crop = all.crop, model = all.model }, is_blurred)
		known[at] = new
		return new
	end
	--: is_function(seen, { Optional(String), Optional(String), Optional(Number) }, { seens.Seen })
	return { set = function(layers)
		own = layers
		other()
	end, own = function()
		noted:read("")
		return own
	end, seen = seen, is_dark = is_dark, blurs = function(whether)
		if whether == is_blurred then return end
		is_blurred = whether
		other()
	end, can_blur = function() return is_blurred end, redress = other, by_desktop = function(whether)
		if whether == wants_dark then return end
		wants_dark = whether
		other()
	end }
end
--: is_function(M.new, { Layers }, { Look })

return M
