-- What somebody can say about how everything looks, in layers of which each holds over the one before, and what comes out for each thing (everything.seen).
--
--   layers.read(text, faults) -> Layers, or an error if it can't be read at all. What can't be used is said in faults, and the rest counts. layers.read_partial(value, where, faults): one of them
--   layers.none(), layers.empty(): nothing said. layers.lay(under, over): puts one over the other. layers.TOGETHER: whose opacity one number says. layers.SIZES: how small and how large each can be
--   layers.new(first) -> Look. first: a Layers that says everything
--     set(layers), own(): what is over it. blurs(whether), by_desktop(is_dark): what the desktop does and has. redress(): something else that looks depend on has changed, such as the person's `still`. is_dark() -> whether the colors are the dark ones
--     seen(type, key) -> everything.seen's Seen of a thing of that type at that place, or with nil of what belongs to no thing. Whoever asks for something while drawing is told when it's another
--   In the file (JSON): { "views": { "json": "tree" or "text", "csv": "table" or "text", … }, "schemas": { "on": true or false, "formats": { "yaml": false, … }, "files": { a pattern: the address or path of a schema, or "none" }, "sites": { a host: true } }, "as": "dark" or "light", "all": Partial, "light": Partial, "dark": Partial, "types": { "picture": Partial, … }, "things": { a path: Partial } }, all of it optional. What comes
--     later here holds over what comes before. Partial: "colors": { "paper": "#ffffff", "ink", "pale", "line", "accent" }; "opacity": a number from 0 to 1 for all of them, or { "window", "finder", "menu", "marking", "small", "line" }: marking: the marking menu; as "menu", if it isn't said. small: what lies on a sheet in a
--     folder; as the window, if it isn't said later than that. line: edges; "blur": whether what is behind is blurred where the desktop can: without a word, unless nothing is behind the letters; "contrast": { "plain", "blurred" }: below which an edge is around letters by itself;
--     "through": whether clicks on empty space go to what is behind the window; "sort", "filter": how folders are sorted and what is shown of them at first (everything.arranging);
--     "letters", "round", "space": how many times as large; "outline": that of the edge around letters, 0: none; "behind": "nothing", "color" or "checkerboard"
local changes = require("things.changes")
local json = require("web.json")
local looks = require("ui.looks")
local schema_settings = require("data.schema_settings")
local seens = require("everything.seen")

local M = {}

--: local Json = json.Json
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), blur = Optional(Boolean), through = Optional(Boolean), sort = Optional(Map(String, String)), filter = Optional(Map(String, String)) }
--: Layers = { views = Map(String, String), schemas = schema_settings.Settings, as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Look = { set = Function({ Layers }, {}), own = Function({}, { Layers }), seen = Function({ Optional(String), Optional(String) }, { seens.Seen }), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}) }

local COLORS = { paper = true, ink = true, pale = true, line = true, accent = true } --: is(COLORS, Set(String))
local PLACES = { window = true, finder = true, menu = true, marking = true, small = true, line = true } --: is(PLACES, Set(String))
-- Those that one number says.
local TOGETHER = { "window", "finder", "menu" } --: is(TOGETHER, List(String))
local SURE = { plain = true, blurred = true } --: is(SURE, Set(String))
-- How small and how large each can be.
local SIZES = { letters = { 0.5, 4 }, round = { 0, 4 }, space = { 0, 4 }, outline = { 0, 4 } } --: is(SIZES, Map(String, List(Number)))
local BEHIND = { nothing = true, color = true, checkerboard = true } --: is(BEHIND, Set(String))

M.TOGETHER, M.SIZES = TOGETHER, SIZES

local function none() return { colors = {}, opacity = {}, contrast = {}, sizes = {}, behind = nil, blur = nil, through = nil, sort = nil, filter = nil } end
--: is_function(none, {}, { Partial })
M.none = none

local function fields_of(value, where, faults)
	--: is(value, Json); is(where, String); is(faults, List(String))
	if type(value) == "table" and value.is == "object" then return value.fields end
	faults[#faults + 1] = where .. " must be an object in braces"
	return {}
end
--: is_function(fields_of, { Json, String, List(String) }, { Map(String, Json) })

-- What can't be used is said in faults, and the rest counts.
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
	out.sort, out.filter = words("sort"), words("filter")
	local behind = fields.behind
	if type(behind) == "string" and BEHIND[behind] then out.behind = behind elseif behind ~= nil then wrong(where .. ": behind must be \"nothing\", \"color\" or \"checkerboard\"") end
	for name, one in pairs(fields) do
		local size = SIZES[name]
		if size then out.sizes[name] = number(one, name, size[1] or 0, size[2] or 0)
		elseif name ~= "colors" and name ~= "opacity" and name ~= "contrast" and name ~= "behind" and name ~= "blur" and name ~= "through" and name ~= "sort" and name ~= "filter" then wrong(("%s: unknown setting “%s”"):format(where, name)) end
	end
	return out
end
--: is_function(read_partial, { Optional(Json), String, List(String) }, { Partial })

-- An error, if it can't be read at all.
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
	under.behind = over.behind or under.behind
	if over.blur ~= nil then under.blur = over.blur end
	if over.through ~= nil then under.through = over.through end
	under.sort, under.filter = over.sort or under.sort, over.filter or under.filter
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
	-- Only the places that say something of their own have a look of their own.
	local function seen(type_name, key)
		--: is(type_name, Optional(String)); is(key, Optional(String))
		noted:read("")
		local at = (type_name or "") .. "\0" .. (key and own.things[key] and key or "")
		local before = known[at]
		if before then return before end
		local all, shade = none(), is_dark()
		for _, layers in ipairs({ first, own }) do
			lay(all, layers.all)
			lay(all, shade and layers.dark or layers.light)
			lay(all, layers.types[type_name or ""])
			lay(all, layers.things[key or ""])
		end
		local new = seens.new({ colors = all.colors, opacity = all.opacity, contrast = all.contrast, sizes = all.sizes, behind = all.behind or "color", blur = all.blur, through = all.through == true, sort = all.sort or {}, filter = all.filter or {} }, is_blurred)
		known[at] = new
		return new
	end
	--: is_function(seen, { Optional(String), Optional(String) }, { seens.Seen })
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
