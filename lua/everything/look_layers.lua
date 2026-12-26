-- The layers of appearance settings, each overriding the previous ones, and the resulting look for each thing (everything.seen).
--
--   layers.read(text, faults) -> Layers, or an error if the text isn't valid. Invalid values are added to faults and ignored. layers.read_partial(value, where, faults): reads a single Partial
--   layers.none(), layers.empty(): without any settings. layers.lay(under, over): merges two. layers.TOGETHER: the parts that a single opacity value applies to. layers.SIZES: the allowed ranges
--   layers.new(first) -> Look. first: a Layers with a value for everything
--     set(layers), own(): the user's layers. blurs(whether), by_desktop(is_dark): the desktop's capabilities and theme. redress(): something else that the looks depend on has changed, such as the setting `still`. is_dark() -> whether the dark colors are used
--     seen(type, key) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. Whoever calls it while drawing is notified when it changes
--
-- The file is JSON, and all fields are optional. Later ones override earlier ones:
--   { "views": { "json": "tree" or "text", "csv": "table" or "text", … }, "schemas": Schemas, "as": "dark" or "light", "all": Partial, "light": Partial, "dark": Partial, "types": { "picture": Partial, … }, "things": { a path: Partial } }
-- Schemas: { "on": true or false, "formats": { "yaml": false, … }, "files": { a pattern: the address or path of a schema, or "none" }, "sites": { a host: true } }
-- Partial:
--   "colors": { "paper": "#ffffff", "ink", "pale", "line", "accent" }
--   "opacity": 0 to 1 for everything, or { "window", "finder", "menu", "marking", "small", "line" }. marking: the marking menu, by default like menus, but at least 0.9. small: items in a folder, by default like the window. line: edges
--   "blur": whether the desktop blurs the background, if it can. Default: yes, unless letters have no background
--   "contrast": { "plain", "blurred" }: letters get an outline if their contrast could be below this
--   "outline": the strength of that outline, 0: none
--   "letters", "round", "space": size factors
--   "through": whether clicks on empty space go to the window behind
--   "sort", "filter", "layout": how folders are sorted, what they show at first, and whether as tiles or as a list (everything.arranging)
--   "help": { "problems", "completion", "explanations" }: true or false: what is shown by itself while typing (ui.field_help)
--   "controls": { "actions", "more", "tools", … }: false: this isn't shown beside windows. CONTROLS has all names
--   "crop": { "outside": how much what is left out is covered with the color "mask", 0 to 1; "outline": the width of the line around what is kept, relative to a normal one }
--   "editor": { "line_numbers", "wrap", "indent_guides", "whitespace", "same_word", "position", "position_always" }: true or false. One that isn't set depends on the text (everything.open_text)
--   "behind": "nothing", "color" or "checkerboard"
local changes = require("things.changes")
local json = require("web.json")
local looks = require("ui.looks")
local schema_settings = require("data.schema_settings")
local seens = require("everything.seen")

local M = {}

--: local Json = json.Json
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), blur = Optional(Boolean), through = Optional(Boolean), sort = Optional(Map(String, String)), filter = Optional(Map(String, String)), layout = Optional(Map(String, String)), help = Map(String, Boolean), editor = Map(String, Boolean), controls = Map(String, Boolean), crop = Map(String, Number) }
--: Layers = { views = Map(String, String), schemas = schema_settings.Settings, as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Look = { set = Function({ Layers }, {}), own = Function({}, { Layers }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}) }

local COLORS = { mask = true, paper = true, ink = true, pale = true, line = true, accent = true } --: is(COLORS, Set(String))
local PLACES = { window = true, finder = true, menu = true, marking = true, small = true, line = true } --: is(PLACES, Set(String))
-- The parts that a single opacity value applies to.
local TOGETHER = { "window", "finder", "menu" } --: is(TOGETHER, List(String))
local SURE = { plain = true, blurred = true } --: is(SURE, Set(String))
-- The allowed ranges.
local SIZES = { letters = { 0.5, 4 }, round = { 0, 4 }, space = { 0, 4 }, outline = { 0, 4 } } --: is(SIZES, Map(String, List(Number)))
local HELP = { problems = true, completion = true, explanations = true } --: is(HELP, Set(String))
local EDITOR = { line_numbers = true, wrap = true, indent_guides = true, whitespace = true, same_word = true, position = true, position_always = true } --: is(EDITOR, Set(String))
local BEHIND = { nothing = true, color = true, checkerboard = true } --: is(BEHIND, Set(String))

-- What can stand beside a window (everything.shipped has where), except for what is said and typed there.
M.CONTROLS = { "name", "handle", "copy_path", "info", "actions", "more", "tools", "changes", "player", "speed", "sound_track", "subtitles", "filter", "filter_rows", "sort", "layout" } --: is(M.CONTROLS, List(String))
local CONTROLS = {} --: is(CONTROLS, Set(String))
for _, one in ipairs(M.CONTROLS) do CONTROLS[one] = true end
local CROP = { outside = { 0, 1 }, outline = { 0, 4 } } --: is(CROP, Map(String, List(Number)))

M.TOGETHER, M.SIZES = TOGETHER, SIZES

local function none() return { colors = {}, opacity = {}, contrast = {}, sizes = {}, behind = nil, blur = nil, through = nil, sort = nil, filter = nil, layout = nil, help = {}, editor = {}, controls = {}, crop = {} } end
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
	for name, there in pairs({ help = { names = HELP, into = out.help }, editor = { names = EDITOR, into = out.editor }, controls = { names = CONTROLS, into = out.controls } }) do
		local given = fields[name]
		if given ~= nil then
			for key, one in pairs(fields_of(given, where .. ": " .. name, faults)) do
				if not there.names[key] then wrong(("%s: unknown name in %s: “%s”"):format(where, name, key))
				elseif type(one) == "boolean" then there.into[key] = one else wrong(("%s: %s of %s must be true or false"):format(where, key, name)) end
			end
		end
	end
	local crop = fields.crop
	if crop ~= nil then
		for key, one in pairs(fields_of(crop, where .. ": crop", faults)) do
			local size = CROP[key]
			if size then out.crop[key] = number(one, key .. " of crop", size[1] or 0, size[2] or 0) else wrong(("%s: unknown name in crop: “%s”"):format(where, key)) end
		end
	end
	local behind = fields.behind
	if type(behind) == "string" and BEHIND[behind] then out.behind = behind elseif behind ~= nil then wrong(where .. ": behind must be \"nothing\", \"color\" or \"checkerboard\"") end
	for name, one in pairs(fields) do
		local size = SIZES[name]
		if size then out.sizes[name] = number(one, name, size[1] or 0, size[2] or 0)
		elseif name ~= "colors" and name ~= "opacity" and name ~= "contrast" and name ~= "behind" and name ~= "blur" and name ~= "through" and name ~= "sort" and name ~= "filter" and name ~= "layout" and name ~= "help" and name ~= "editor" and name ~= "controls" and name ~= "crop" then wrong(("%s: unknown setting “%s”"):format(where, name)) end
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
	local out = { views = {}, schemas = schema_settings.none(), as = nil, all = read_partial(fields.all, "all", faults), light = read_partial(fields.light, "light", faults), dark = read_partial(fields.dark, "dark", faults), types = {}, things = {} } --: is(out, Layers)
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
	if types ~= nil then for name, one in pairs(fields_of(types, "types", faults)) do out.types[name] = read_partial(one, name, faults) end end
	if things ~= nil then for name, one in pairs(fields_of(things, "things", faults)) do out.things[name] = read_partial(one, name, faults) end end
	for name in pairs(fields) do
		if name ~= "views" and name ~= "schemas" and name ~= "as" and name ~= "all" and name ~= "light" and name ~= "dark" and name ~= "types" and name ~= "things" then faults[#faults + 1] = ("unknown setting “%s”"):format(name) end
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
	under.behind = over.behind or under.behind
	if over.blur ~= nil then under.blur = over.blur end
	if over.through ~= nil then under.through = over.through end
	under.sort, under.filter, under.layout = over.sort or under.sort, over.filter or under.filter, over.layout or under.layout
end
--: is_function(lay, { Partial, Optional(Partial) }, {})

local function empty() return { views = {}, schemas = schema_settings.none(), as = nil, all = none(), light = none(), dark = none(), types = {}, things = {} } end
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
			lay(all, layers.types[type_name or ""])
			lay(all, layers.things[key or ""])
		end
		if least and (all.opacity.window or 1) < least then all.opacity.window = least end
		local new = seens.new({ colors = all.colors, opacity = all.opacity, contrast = all.contrast, sizes = all.sizes, behind = all.behind or "color", blur = all.blur, through = all.through == true, sort = all.sort or {}, filter = all.filter or {}, layout = all.layout or {}, help = all.help, editor = all.editor, controls = all.controls, crop = all.crop }, is_blurred)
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
	end, redress = other, by_desktop = function(whether)
		if whether == wants_dark then return end
		wants_dark = whether
		other()
	end }
end
--: is_function(M.new, { Layers }, { Look })

return M
