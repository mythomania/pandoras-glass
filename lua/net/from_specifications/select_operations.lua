-- Keeps of the description of a service only some operations, with all that they need, and without what is written for people:
--
--   bin/luajit lua/net/from_specifications/select_operations.lua KIND FILE OPERATION ... > data/net/NAME.json
--     KIND: openapi (as JSON), smithy, butlerd or codex. An OPERATION is called as the description does: its operationId, or its name
--
-- S3's was 3 MB, and Matrix's is 2 MB. What came of it is read as the whole would be (net.openapi, net.smithy). Their licenses are in licenses/:
--   data/net/s3.json       https://github.com/aws/api-models-aws, models/s3/service/2006-03-01
--   data/net/matrix.json   https://spec.matrix.org, client-server API v1.11
--   data/net/butlerd.json  https://github.com/itchio/butler, butlerd/generous/spec/butlerd.json
--   data/net/mailpit.json  what Mailpit 1.33.1 answers at /api/v1/swagger.json
--   data/net/codex.json    https://github.com/openai/codex, codex_app_server_protocol.v2.schemas.json of what `codex app-server generate-json-schema` of 0.172.0 writes
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
local json = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/").require("web.json")
local kind, path = arg[1], arg[2]
local wanted = {}
for i = 3, #arg do wanted[arg[i]] = false end
local file = assert(io.open(path, "rb"))
local document = assert(json.parse(file:read("*a"), 400))
file:close()

local function object(fields) return { discriminator = "object", fields = fields } end

-- By what is asked for, starting with `queue`: take(name) -> the value to keep. look(value, more) calls more(name) for each that this one needs.
local function reach(queue, take, look)
	local kept, i = {}, 1
	while queue[i] do
		local name = queue[i]
		if not kept[name] then
			kept[name] = assert(take(name), "there is no " .. name)
			look(kept[name], function(more) queue[#queue + 1] = more end)
		end
		i = i + 1
	end
	return kept
end
local function each_text(value, hear)
	if type(value) ~= "table" then return end
	for key, one in pairs(value.fields or value.items or {}) do
		if type(one) == "string" then hear(key, one) else each_text(one, hear) end
	end
end

local FOR_PEOPLE = { description = true, summary = true, example = true, examples = true, externalDocs = true }
-- are_names: whether the fields are called as whoever wrote it wanted.
local function without_words(value, are_names)
	if type(value) ~= "table" then return value end
	if value.discriminator == "list" then
		local items = {}
		for i, one in ipairs(value.items) do items[i] = without_words(one, false) end
		return { discriminator = "list", items = items }
	end
	if value.discriminator ~= "object" then return value end
	local fields = {}
	for name, one in pairs(value.fields) do
		if are_names or not (FOR_PEOPLE[name] or name:find("^x%-")) then fields[name] = without_words(one, not are_names and (name == "properties" or name == "responses" or name == "headers" or name == "default")) end
	end
	return object(fields)
end

local KEEP = {}

function KEEP.smithy()
	local shapes = document.fields.shapes.fields
	local function short(id) return id:match("#(.*)$") end
	for id, shape in pairs(shapes) do
		if shape.fields.type == "service" then
			local operations = {}
			for _, one in ipairs(shape.fields.operations.items) do
				if wanted[short(one.fields.target)] ~= nil then
					wanted[short(one.fields.target)] = true
					operations[#operations + 1] = one
				end
			end
			shape.fields.operations = { discriminator = "list", items = operations }
			shape.fields.resources = nil
		end
		local function strip(traits)
			for name in pairs(traits.fields) do
				if name == "smithy.api#documentation" or name == "smithy.api#examples" or name:find("^smithy%.rules#") or name:find("^smithy%.waiters#") or name:find("^smithy%.test#") then traits.fields[name] = nil end
			end
		end
		if shape.fields.traits then strip(shape.fields.traits) end
		for _, member in pairs(shape.fields.members and shape.fields.members.fields or {}) do
			if member.fields.traits then strip(member.fields.traits) end
		end
	end
	local queue = {}
	for id, shape in pairs(shapes) do
		if shape.fields.type == "service" then queue[#queue + 1] = id end
	end
	document.fields.shapes = object(reach(queue, function(id) return shapes[id] end, function(shape, more)
		each_text(shape, function(key, text)
			if key == "target" and shapes[text] then more(text) end
		end)
	end))
end

function KEEP.openapi()
	local paths = {}
	for name, item in pairs(document.fields.paths.fields) do
		local own, any = {}, false
		for method, one in pairs(item.fields) do
			local id = type(one) == "table" and one.fields and one.fields.operationId
			if not id then own[method] = one
			elseif wanted[id] ~= nil then
				wanted[id], any = true, true
				own[method] = one
			end
		end
		if any then paths[name] = object(own) end
	end
	document.fields.paths = object(paths)
	local info = document.fields.info
	document = without_words(document, false)
	document.fields.info = object({ title = info.fields.title, version = info.fields.version, license = info.fields.license })
	document.fields.tags, document.fields.servers = nil, nil
	-- What "#/components/schemas/Thing" leads to.
	local function at(place, from)
		local value = from
		for step in place:sub(3):gmatch("[^/]+") do value = value and value.fields and value.fields[(step:gsub("~1", "/"):gsub("~0", "~"))] end
		return value
	end
	local queue = {}
	local function links(value, more)
		each_text(value, function(key, text)
			if key == "$ref" then more(text) end
		end)
	end
	links(document.fields.paths, function(place) queue[#queue + 1] = place end)
	local kept = reach(queue, function(place) return at(place, document) end, links)
	local keys = document.fields.components and document.fields.components.fields.securitySchemes
	document.fields.components, document.fields.definitions, document.fields.responses, document.fields.parameters = nil, nil, nil, nil
	if keys then document.fields.components = object({ securitySchemes = keys }) end
	for place, value in pairs(kept) do
		local steps, into = {}, document
		for step in place:sub(3):gmatch("[^/]+") do steps[#steps + 1] = step end
		for i = 1, #steps - 1 do
			into.fields[steps[i]] = into.fields[steps[i]] or object({})
			into = into.fields[steps[i]]
		end
		into.fields[steps[#steps]] = value
	end
end

function KEEP.butlerd()
	local by_name = {}
	for _, list in ipairs({ "structTypes", "enumTypes" }) do for _, one in ipairs(document.fields[list].items) do by_name[one.fields.name] = { list = list, value = one } end end
	local queue = {}
	local function links(value, more)
		each_text(value, function(key, text)
			for name in key == "type" and text:gmatch("[%w]+") or function() end do if by_name[name] then more(name) end end
		end)
	end
	for _, list in ipairs({ "requests", "notifications" }) do
		local kept = {}
		for _, one in ipairs(document.fields[list].items) do
			if wanted[one.fields.method] ~= nil then
				wanted[one.fields.method] = true
				kept[#kept + 1] = one
				links(one, function(name) queue[#queue + 1] = name end)
			end
		end
		document.fields[list] = { discriminator = "list", items = kept }
	end
	local kept = reach(queue, function(name) return by_name[name].value end, links)
	for _, list in ipairs({ "structTypes", "enumTypes" }) do
		local some = {}
		for _, one in ipairs(document.fields[list].items) do if kept[one.fields.name] then some[#some + 1] = one end end
		document.fields[list] = { discriminator = "list", items = some }
	end
	local function strip(value)
		if type(value) ~= "table" then return end
		if value.fields then value.fields.doc = nil end
		for _, one in pairs(value.fields or value.items or {}) do strip(one) end
	end
	strip(document)
end

-- Its answers are called like what they answer: ThreadStartParams, ThreadStartResponse. What a session consists of grows with each version, so that
-- is left as anything, and whoever reads it has to know what to do with a kind that is new.
function KEEP.codex()
	local all, requests, queue = document.fields.definitions.fields, {}, {}
	for _, one in ipairs(all.ClientRequest.fields.oneOf.items) do
		local properties = one.fields.properties.fields
		local name, takes = properties.method.fields.enum.items[1], properties.params.fields["$ref"]
		if wanted[name] ~= nil then
			wanted[name] = true
			local of = takes:match("([^/]+)Params$")
			requests[#requests + 1] = object({ method = name, takes = of .. "Params", gives = of .. "Response" })
			queue[#queue + 1], queue[#queue + 2] = of .. "Params", of .. "Response"
		end
	end
	all.ThreadItem = object({})
	local kept = reach(queue, function(name) return all[name] and without_words(all[name], false) end, function(value, more)
		each_text(value, function(key, text) if key == "$ref" then more(text:match("[^/]+$")) end end)
	end)
	document = object({ requests = { discriminator = "list", items = requests }, definitions = object(kept) })
end

assert(KEEP[kind], "openapi, smithy, butlerd or codex?")()
for name, is_there in pairs(wanted) do assert(is_there, "there is no operation " .. name) end
io.write(json.serialize(document), "\n")
