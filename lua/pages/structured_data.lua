-- What pages say for programs: JSON-LD (https://www.w3.org/TR/json-ld11/), microdata
-- (https://html.spec.whatwg.org/multipage/microdata.html) and OpenGraph (https://ogp.me).
--
--   facts.of(root) -> a list of Facts. root: pages.html's tree
--   facts.text(fact, name) -> the first text of this name, or nil. facts.thing(fact, name) -> the first Fact of this name, or nil
--   Fact: kinds: what it is, such as { "Event" }: without "https://schema.org/". OpenGraph's are "og:website"
--     properties: Said.discriminator: "text", or "thing": a Fact in it
local json = require("web.json")
local html = require("pages.html")
local schema = require("net.json_schema")
local xml = require("net.xml")

local M = {}

--: SaidText = { discriminator = "text", name = String, text = String }
--: SaidThing = { discriminator = "thing", name = String, nested_item = StructuredDataItem }
--: Said = OneOf(SaidText, SaidThing)
--: StructuredDataItem = { kinds = List(String), properties = List(Said) }

local DEEPEST = 20

local function kind_of(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("^https?://schema%.org/", ""):gsub("^schema:", ""))
end

local function from_json(value, depth)
	--: is(value, schema.Fields)
	--: is(depth, Number)
	--: returns(StructuredDataItem)
	local own = { kinds = {}, properties = {} } --: is(own, StructuredDataItem)
	for _, one in ipairs(schema.items_from_json(value["@type"]) or { value["@type"] or false }) do if type(one) == "string" then own.kinds[#own.kinds + 1] = kind_of(one) end end
	for _, name in ipairs(schema.list_sorted_names(value)) do
		if name:sub(1, 1) == "@" and name ~= "@id" then continue end
		for _, one in ipairs(schema.items_from_json(value[name]) or { value[name] or false }) do
			local inner = schema.fields_from_json(one)
			if inner and inner["@value"] ~= nil then
				local plain = inner["@value"]
				if type(plain) == "string" then own.properties[#own.properties + 1] = { discriminator = "text", name = name, text = plain } end
			elseif inner then if depth < DEEPEST then own.properties[#own.properties + 1] = { discriminator = "thing", name = name, nested_item = from_json(inner, depth + 1) } end
			elseif type(one) == "string" then own.properties[#own.properties + 1] = { discriminator = "text", name = name, text = one }
			elseif type(one) == "number" then own.properties[#own.properties + 1] = { discriminator = "text", name = name, text = one % 1 == 0 and ("%.0f"):format(one) or tostring(one) }
			elseif type(one) == "boolean" and value[name] ~= nil then own.properties[#own.properties + 1] = { discriminator = "text", name = name, text = tostring(one) } end
		end
	end
	return own
end

-- Section 5.2.4 there: where the value is depends on the element.
local VALUES = { meta = "content", audio = "src", embed = "src", iframe = "src", img = "src", source = "src", track = "src", video = "src", a = "href", area = "href", link = "href", object = "data", data = "value", meter = "value", time = "datetime" }
--: is(VALUES, Map(String, String))
local function from_microdata(element, depth)
	--: is(element, xml.XmlElement)
	--: is(depth, Number)
	--: returns(StructuredDataItem)
	local own = { kinds = {}, properties = {} } --: is(own, StructuredDataItem)
	for one in (element.attributes.itemtype or ""):gmatch("%S+") do own.kinds[#own.kinds + 1] = kind_of(one) end
	html.visit_descendant_elements(element, function(inner)
		local names, is_item = inner.attributes.itemprop, inner.attributes.itemscope ~= nil
		if names then
			local thing = is_item and depth < DEEPEST and from_microdata(inner, depth + 1) or nil
			-- "content" only counts for some elements, but is used with all.
			local text = inner.attributes.content or inner.attributes[VALUES[inner.name] or ""] or html.get_visible_text(inner)
			for name in names:gmatch("%S+") do own.properties[#own.properties + 1] = thing and { discriminator = "thing", name = name, nested_item = thing } or { discriminator = "text", name = name, text = text } end
		end
		return is_item
	end)
	return own
end

function M.extract_items(root)
	--: is(root, xml.XmlElement)
	--: returns(List(StructuredDataItem))
	local all, graph = {}, { kinds = {}, properties = {} }
	--: is(all, List(StructuredDataItem)); is(graph, StructuredDataItem)
	local function add(value)
		--: is(value, json.Json)
		--: returns()
		for _, one in ipairs(schema.items_from_json(value) or { value }) do
			local fields = schema.fields_from_json(one)
			local inner = fields and fields["@graph"]
			if inner ~= nil then add(inner) elseif fields then all[#all + 1] = from_json(fields, 1) end
		end
	end
	html.visit_descendant_elements(root, function(element)
		local own = element.attributes
		local name, content = own.property, own.content
		if element.name == "script" and (own.type or ""):lower():find("^application/ld%+json") then
			local node = element.nodes[1]
			local value = node and node.discriminator == "text" and json.parse(node.text)
			if value then add(value) end
		elseif element.name == "meta" and name and content and name:find("^%a+:") then
			if name == "og:type" then graph.kinds = { "og:" .. content } end
			graph.properties[#graph.properties + 1] = { discriminator = "text", name = name, text = content }
		elseif own.itemscope and not own.itemprop then all[#all + 1] = from_microdata(element, 1) end
		return false
	end)
	if #graph.properties > 0 then all[#all + 1] = graph end
	return all
end

function M.text(fact, name)
	--: is(fact, StructuredDataItem)
	--: is(name, String)
	--: returns(Optional(String))
	for _, one in ipairs(fact.properties) do if one.discriminator == "text" and one.name == name then return one.text end end
	return nil
end
function M.find_nested_item(fact, name)
	--: is(fact, StructuredDataItem)
	--: is(name, String)
	--: returns(Optional(StructuredDataItem))
	for _, one in ipairs(fact.properties) do if one.discriminator == "thing" and one.name == name then return one.nested_item end end
	return nil
end

return M
