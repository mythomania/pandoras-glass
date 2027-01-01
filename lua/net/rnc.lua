-- Reads schemas in the compact syntax of RELAX NG (ISO/IEC 19757-2, annex C) into types (net.service_types) with the XML names that
-- net.xml_values needs.
--
-- The types don't express the order of elements or which elements require each other. If an element has several forms, a field is required
-- if all forms require it. Not supported: include, external, nested grammars, "|=" and "&=".
local types = require("net.service_types")

local M = {}

--: local Type = types.DataType
--: RootElement = { xml_namespace = String, name = String, type = Type }
--: RncToken = { discriminator = OneOf("word", "text", "mark"), text = String }
-- pattern_operator: ",", "&" or "|" for groups, "?", "*" or "+" for repetition.
--: RncPattern = { discriminator = OneOf("group", "often", "element", "attribute", "ref", "text", "words", "data", "empty"), pattern_operator = String, text = String, nodes = List(RncPattern) }
--: ElementContent = { fields = List(types.Field), text_types = List(Type), allows_others = Boolean }

local MAX_DEPTH = 24

local function tokenize(text)
	--: is(text, String)
	--: returns(List(RncToken))
	local list, position = {}, 1
	--: is(list, List(RncToken))
	while position <= #text do
		local space = text:match("^%s+()", position) or text:match("^#[^\n]*()", position)
		if space then position = space continue end
		local quoted, quoted_end = text:match('^"([^"]*)"()', position)
		if quoted and quoted_end then list[#list + 1] = { discriminator = "text", text = quoted } position = quoted_end continue end
		local word, end_position = text:match("^([%a_][%w_.-]*:%*)()", position)
		if not word then word, end_position = text:match("^\\?([%a_][%w_.:-]*)()", position) end
		if word and end_position then list[#list + 1] = { discriminator = "word", text = word } position = end_position continue end
		list[#list + 1] = { discriminator = "mark", text = text:sub(position, position) }
		position = position + 1
	end
	return list
end

-- Returns the elements that a document can start with, and the problems found in the schema.
function M.parse_schema(text)
	--: is(text, String)
	--: returns(List(RootElement), List(String))
	local tokens, position = tokenize(text), 1
	local problems, namespace_by_prefix, definitions = {}, { xml = "http://www.w3.org/XML/1998/namespace" }, {}
	--: is(problems, List(String)); is(namespace_by_prefix, Map(String, String)); is(definitions, Map(String, RncPattern))
	local default_namespace = ""

	local function is_next(token_text)
		--: is(token_text, String)
		--: returns(Boolean)
		local token = tokens[position]
		return token ~= nil and token.discriminator ~= "text" and token.text == token_text
	end
	local function skip_token(token_text)
		--: is(token_text, String)
		--: returns(Boolean)
		if not is_next(token_text) then return false end
		position = position + 1
		return true
	end
	-- Annotations "[ ... ]" are for other tools.
	local function skip_annotations()
		while skip_token("[") do
			local depth = 1
			while depth > 0 and tokens[position] do
				if is_next("[") then depth = depth + 1 elseif is_next("]") then depth = depth - 1 end
				position = position + 1
			end
		end
	end
	local parse_pattern
	local function parse_braced_pattern()
		--: returns(RncPattern)
		if not skip_token("{") then
			problems[#problems + 1] = "a { is missing"
			return { discriminator = "empty", pattern_operator = "", text = "", nodes = {} }
		end
		local inner_pattern = parse_pattern()
		if not skip_token("}") then problems[#problems + 1] = "a } is missing" end
		return inner_pattern
	end
	local function parse_primary()
		--: returns(RncPattern)
		skip_annotations()
		local token = tokens[position]
		position = position + 1
		if not token then return { discriminator = "empty", pattern_operator = "", text = "", nodes = {} } end
		if token.discriminator == "text" then return { discriminator = "words", pattern_operator = "", text = token.text, nodes = {} } end
		if token.discriminator == "mark" then
			if token.text ~= "(" then
				problems[#problems + 1] = "can't be read: " .. token.text
				return { discriminator = "empty", pattern_operator = "", text = "", nodes = {} }
			end
			local inner_pattern = parse_pattern()
			if not skip_token(")") then problems[#problems + 1] = "a ) is missing" end
			return inner_pattern
		end
		local word = token.text
		if word == "element" or word == "attribute" then
			-- Name classes such as "* - (a | b)" and "atom:* - ..." are read as any name.
			local name = tokens[position]
			position = position + 1
			local name_class = name and name.text or "*"
			if name_class:sub(-1) == "*" or name_class == "(" then
				name_class = "*"
				while tokens[position] and not is_next("{") do position = position + 1 end
			end
			local inner = parse_braced_pattern()
			return { discriminator = word == "element" and "element" or "attribute", pattern_operator = "", text = name_class, nodes = { inner } }
		elseif word == "text" or word == "string" or word == "token" then return { discriminator = "text", pattern_operator = "", text = "", nodes = {} }
		elseif word == "empty" or word == "notAllowed" then return { discriminator = "empty", pattern_operator = "", text = "", nodes = {} }
		elseif word == "mixed" or word == "list" then
			local inner = parse_braced_pattern()
			return { discriminator = "group", pattern_operator = ",", text = "", nodes = { { discriminator = "text", pattern_operator = "", text = "", nodes = {} }, inner } }
		elseif word:find(":", 1, true) then
			if is_next("{") then
				while tokens[position] and not is_next("}") do position = position + 1 end
				position = position + 1
			end
			return { discriminator = "data", pattern_operator = "", text = word:match(":(.*)$") or word, nodes = {} }
		end
		return { discriminator = "ref", pattern_operator = "", text = word, nodes = {} }
	end
	local function parse_repeated()
		--: returns(RncPattern)
		local repeated = parse_primary()
		for _, mark in ipairs({ "?", "*", "+" }) do if skip_token(mark) then
			local repetition = { discriminator = "often", pattern_operator = mark, text = "", nodes = { repeated } }
			--: is(repetition, RncPattern)
			repeated = repetition
		end end
		return repeated
	end
	function parse_pattern()
		--: returns(RncPattern)
		local first = parse_repeated()
		local nodes, mark = { first }, ""
		--: is(nodes, List(RncPattern))
		while is_next(",") or is_next("&") or is_next("|") do
			local token = tokens[position]
			if token then mark = token.text end
			position = position + 1
			nodes[#nodes + 1] = parse_repeated()
		end
		if #nodes == 1 then return first end
		return { discriminator = "group", pattern_operator = mark, text = "", nodes = nodes }
	end

	while tokens[position] do
		skip_annotations()
		local keyword_token = tokens[position]
		local keyword = keyword_token and keyword_token.text or ""
		position = position + 1
		if keyword == "namespace" or keyword == "default" or keyword == "datatypes" then
			local is_default = keyword == "default"
			if is_default then skip_token("namespace") end
			local name = tokens[position]
			if name and name.text ~= "=" then position = position + 1 else name = nil end
			skip_token("=")
			local value_token = tokens[position]
			position = position + 1
			if value_token and keyword ~= "datatypes" then
				if name then namespace_by_prefix[name.text] = value_token.text end
				if is_default then default_namespace = value_token.text end
			end
		elseif skip_token("=") then definitions[keyword] = parse_pattern()
		else problems[#problems + 1] = "can't be read: " .. keyword end
	end

	local function split_qualified_name(name)
		--: is(name, String)
		--: returns(String, String)
		local prefix, local_name = name:match("^([^:]*):(.*)$")
		if not prefix or not local_name then return default_namespace, name end
		if not namespace_by_prefix[prefix] then problems[#problems + 1] = "no namespace " .. prefix end
		return namespace_by_prefix[prefix] or "", local_name
	end

	-- Merges two forms of the same element or attribute into one type.
	local merge_types
	function merge_types(a, b, depth)
		--: is(a, Type)
		--: is(b, Type)
		--: is(depth, Number)
		--: returns(Type)
		if depth > MAX_DEPTH then return a end
		if a.discriminator == "text" and b.discriminator == "text" then
			local first_choices, second_choices = a.choices, b.choices
			if not first_choices or not second_choices then return { discriminator = "text" } end
			local choices, seen_choices = {}, {}
			--: is(choices, List(String)); is(seen_choices, Set(String))
			for _, choice_list in ipairs({ first_choices, second_choices }) do for _, choice in ipairs(choice_list) do
				if not seen_choices[choice] then choices[#choices + 1] = choice end
				seen_choices[choice] = true
			end end
			return { discriminator = "text", choices = choices }
		end
		local first_record, second_record = types.as_record(a), types.as_record(b)
		if not first_record and not second_record then return a end
		local fields = {}
		--: is(fields, List(types.Field))
		-- If one of the forms is a text, it becomes the field for the text of the element.
		local text_fields = { { name = "", data_type = { discriminator = "text" }, is_required = false, xml_mapping = { name = "", is_attribute = false, is_flattened = false } } }
		--: is(text_fields, List(types.Field))
		local first_fields, second_fields = first_record and first_record.fields or text_fields, second_record and second_record.fields or text_fields
		for _, field in ipairs(first_fields) do
			local other_field = nil
			--: is(other_field, Optional(types.Field))
			for _, second_field in ipairs(second_fields) do if second_field.name == field.name then other_field = second_field end end
			fields[#fields + 1] = { name = field.name, data_type = other_field and merge_types(field.data_type, other_field.data_type, depth + 1) or field.data_type, is_required = field.is_required and other_field ~= nil and other_field.is_required, xml_mapping = field.xml_mapping }
		end
		for _, second_field in ipairs(second_fields) do
			local is_known = false
			for _, field in ipairs(first_fields) do is_known = is_known or field.name == second_field.name end
			if not is_known then fields[#fields + 1] = { name = second_field.name, data_type = second_field.data_type, is_required = false, xml_mapping = second_field.xml_mapping } end
		end
		return { discriminator = "record", fields = fields, additional_fields_type = first_record and first_record.additional_fields_type or second_record and second_record.additional_fields_type or nil }
	end

	local type_from_pattern
	local function collect_content(node, content, is_required, is_many, depth)
		--: is(node, RncPattern)
		--: is(content, ElementContent)
		--: is(is_required, Boolean)
		--: is(is_many, Boolean)
		--: is(depth, Number)
		--: returns()
		if depth > MAX_DEPTH then return end
		local function add(field)
			--: is(field, types.Field)
			--: returns()
			for i, earlier_field in ipairs(content.fields) do
				if earlier_field.name == field.name then
					local list_type = types.as_list(earlier_field.data_type)
					if not list_type and field.xml_mapping and not field.xml_mapping.is_attribute then
						field.data_type, field.is_required = { discriminator = "list", element_type = field.data_type }, earlier_field.is_required or field.is_required
						field.xml_mapping = { name = field.xml_mapping.name, xml_namespace = field.xml_mapping.xml_namespace, is_attribute = false, is_flattened = true }
						content.fields[i] = field
					end
					return
				end
			end
			content.fields[#content.fields + 1] = field
		end
		local first = node.nodes[1]
		if node.discriminator == "group" then
			if node.pattern_operator ~= "|" then
				for _, inner_node in ipairs(node.nodes) do collect_content(inner_node, content, is_required, is_many, depth + 1) end
				return
			end
			local literal_texts, alternatives = {}, {}
			--: is(literal_texts, List(String)); is(alternatives, List(ElementContent))
			for _, inner_node in ipairs(node.nodes) do
				if inner_node.discriminator == "words" then literal_texts[#literal_texts + 1] = inner_node.text else
					local alternative = { fields = {}, text_types = {}, allows_others = false }
					--: is(alternative, ElementContent)
					collect_content(inner_node, alternative, is_required, is_many, depth + 1)
					alternatives[#alternatives + 1] = alternative
				end
			end
			if #literal_texts > 0 then content.text_types[#content.text_types + 1] = { discriminator = "text", choices = literal_texts } end
			for i, alternative in ipairs(alternatives) do
				content.allows_others = content.allows_others or alternative.allows_others
				for _, text_type in ipairs(alternative.text_types) do content.text_types[#content.text_types + 1] = text_type end
				for _, field in ipairs(alternative.fields) do
					local is_seen, required_count = false, 0
					for j, other_alternative in ipairs(alternatives) do
						for _, other_field in ipairs(other_alternative.fields) do
							if other_field.name == field.name then
								if j < i then is_seen = true end
								if other_field.is_required then required_count = required_count + 1 end
								if j > i then field.data_type = merge_types(field.data_type, other_field.data_type, 0) end
							end
						end
					end
					field.is_required = required_count == #alternatives and #literal_texts == 0
					if not is_seen then add(field) end
				end
			end
		elseif node.discriminator == "often" and first then collect_content(first, content, is_required and node.pattern_operator == "+", is_many or node.pattern_operator ~= "?", depth + 1)
		elseif node.discriminator == "ref" then
			local definition = definitions[node.text]
			if definition then collect_content(definition, content, is_required, is_many, depth + 1) else problems[#problems + 1] = "no rule " .. node.text end
		elseif (node.discriminator == "element" or node.discriminator == "attribute") and first then
			if node.text == "*" then content.allows_others = true return end
			local namespace, name = split_qualified_name(node.text)
			local content_type, is_attribute = type_from_pattern(first, depth + 1), node.discriminator == "attribute"
			if is_attribute then
				if not node.text:find(":", 1, true) then namespace = "" end
				-- The notation of net.xml for attributes with a namespace.
				local attribute_name = namespace ~= "" and "{" .. namespace .. "}" .. name or name
				add({ name = node.text, data_type = content_type, is_required = is_required, xml_mapping = { name = attribute_name, is_attribute = true, is_flattened = false } })
			else
				local list_type = { discriminator = "list", element_type = content_type }
				--: is(list_type, Type)
				add({ name = name, data_type = is_many and list_type or content_type, is_required = is_required, xml_mapping = { name = name, xml_namespace = namespace, is_attribute = false, is_flattened = is_many } })
			end
		elseif node.discriminator == "words" then content.text_types[#content.text_types + 1] = { discriminator = "text", choices = { node.text } }
		elseif node.discriminator == "text" then content.text_types[#content.text_types + 1] = { discriminator = "text" }
		elseif node.discriminator == "data" then
			local name = node.text
			if name:lower():find("integer$") or name == "int" or name == "long" or name == "short" then content.text_types[#content.text_types + 1] = { discriminator = "number", is_integer = true }
			elseif name == "decimal" or name == "double" or name == "float" then content.text_types[#content.text_types + 1] = { discriminator = "number", is_integer = false }
			elseif name == "boolean" then content.text_types[#content.text_types + 1] = { discriminator = "boolean" }
			else content.text_types[#content.text_types + 1] = { discriminator = "text", format = name == "dateTime" and "date-time" or name ~= "string" and name or nil } end
		end
	end
	function type_from_pattern(node, depth)
		--: is(node, RncPattern)
		--: is(depth, Number)
		--: returns(Type)
		local content = { fields = {}, text_types = {}, allows_others = false }
		--: is(content, ElementContent)
		collect_content(node, content, true, false, depth)
		local first_text_type, text_type = content.text_types[1], { discriminator = "text" }
		--: is(text_type, Type)
		if #content.text_types == 1 and first_text_type then text_type = first_text_type end
		if #content.fields == 0 and first_text_type then return text_type end
		if first_text_type then content.fields[#content.fields + 1] = { name = "", data_type = text_type, is_required = false, xml_mapping = { name = "", is_attribute = false, is_flattened = false } } end
		return { discriminator = "record", fields = content.fields, additional_fields_type = content.allows_others and types.create_any_type("others can have more in it") or nil }
	end

	local document_elements = {}
	--: is(document_elements, List(RootElement))
	local function add_document_elements(node, depth)
		--: is(node, RncPattern)
		--: is(depth, Number)
		--: returns()
		local first = node.nodes[1]
		if node.discriminator == "element" and first then
			local namespace, name = split_qualified_name(node.text)
			document_elements[#document_elements + 1] = { xml_namespace = namespace, name = name, type = type_from_pattern(first, 0) }
		elseif node.discriminator == "ref" and depth < MAX_DEPTH then
			local definition = definitions[node.text]
			if definition then add_document_elements(definition, depth + 1) end
		else for _, inner_node in ipairs(node.nodes) do add_document_elements(inner_node, depth + 1) end end
	end
	local start_pattern = definitions.start
	if start_pattern then add_document_elements(start_pattern, 0) else problems[#problems + 1] = "no start" end
	return document_elements, problems
end

return M
