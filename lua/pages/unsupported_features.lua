-- Finds what a page uses that we don't render as browsers do, before layout. It asks the code that styles and renders the page, so there is
-- no second list to keep up to date.
local text_transform = require("pages.text_transform")
local boxes = require("pages.box_tree")
local formulas = require("pages.formulas")
local media = require("pages.media")
local styles = require("pages.styles")
local tree = require("pages.dom_tree")

local M = {}

--: local Element = tree.Element
-- description, condition: as in styles.UnsupportedFeature. sheet_name, line, start_byte: the first place where it's used, as in
-- styles.SourceLocation.
-- element_count: the number of elements that it affects.
--: FeatureUse = { description = String, condition = String, sheet_name = String, line = Number, start_byte = Number, element_count = Number }
--: RequestedResource = { url = String, resource_type = OneOf("picture", "style", "font", "frame", "media") }
-- features: the most frequent first. interactive_features: those that only matter during a user interaction, such as with :hover.
-- requested_resources: each URL that the page loads something from, except for data: URLs. has_scripts: the page contains scripts, which we
-- never run.
--: Report = { features = List(FeatureUse), interactive_features = List(FeatureUse), requested_resources = List(RequestedResource), has_scripts = Boolean }
-- checks_all_widths: for each range of widths that a media query distinguishes, not only for the width in `environment`.
--: Options = { environment = media.MediaEnvironment, checks_all_widths = Boolean, checks_both_color_schemes = Boolean }

-- Elements that we don't render, whatever their style is, with the type of resource that they load, or "".
local RESOURCE_TYPES_OF_UNSUPPORTED_ELEMENTS = { iframe = "frame", frame = "frame", frameset = "", object = "media", embed = "media", video = "media", audio = "media", canvas = "", svg = "", marquee = "", select = "", textarea = "", button = "", progress = "", meter = "", fieldset = "",
	legend = "", applet = "", portal = "frame", keygen = "", bgsound = "" }
--: is(RESOURCE_TYPES_OF_UNSUPPORTED_ELEMENTS, Map(String, String))
local SUPPORTED_INPUT_TYPES = { checkbox = true, radio = true, hidden = true, image = true }
--: is(SUPPORTED_INPUT_TYPES, Set(String))
local SCRIPT_TYPES = { [""] = true, module = true, ["text/javascript"] = true, ["application/javascript"] = true, ["text/ecmascript"] = true, ["application/ecmascript"] = true }
--: is(SCRIPT_TYPES, Set(String))

function M.find(page, sheets, options)
	--: is(page, tree.Page); is(sheets, styles.StyleSheets); is(options, Options)
	--: returns(Report)
	local features_by_key, features, interactive_features, requested_resources, has_scripts = {}, {}, {}, {}, false
	--: is(features_by_key, Map(String, FeatureUse)); is(features, List(FeatureUse)); is(interactive_features, List(FeatureUse)); is(requested_resources, List(RequestedResource))
	-- Keeps an element from being counted again for each width.
	local elements_by_feature = {}
	--: is(elements_by_feature, Map(FeatureUse, Set(Element)))
	local function add_feature(description, condition, location, element, is_interactive)
		--: is(description, String); is(condition, String); is(location, styles.SourceLocation); is(element, Element); is(is_interactive, Boolean)
		--: returns()
		local key = description .. "\0" .. condition .. (is_interactive and "\1" or "\0") .. location.sheet_name .. (location.sheet_name == "" and "" or "\0" .. location.start_byte)
		local known_feature = features_by_key[key]
		local feature = known_feature or { description = description, condition = condition, sheet_name = location.sheet_name, line = location.line, start_byte = location.start_byte, element_count = 0 }
		--: is(feature, FeatureUse)
		local seen_elements = elements_by_feature[feature] or {}
		if not seen_elements[element] then
			seen_elements[element] = true
			feature.element_count = feature.element_count + 1
		end
		elements_by_feature[feature] = seen_elements
		if not known_feature then
			features_by_key[key] = feature
			if is_interactive then interactive_features[#interactive_features + 1] = feature else features[#features + 1] = feature end
		end
	end
	local function add_unsupported_styles(unsupported_features, element)
		--: is(unsupported_features, List(styles.UnsupportedFeature)); is(element, Element)
		--: returns()
		for _, unsupported_feature in ipairs(unsupported_features) do add_feature(unsupported_feature.description, unsupported_feature.condition, unsupported_feature.location, element, unsupported_feature.is_interactive) end
	end
	local function get_element_location(element)
		--: is(element, Element)
		--: returns(styles.SourceLocation)
		return { sheet_name = "", line = 0, start_byte = element.start_byte }
	end
	local seen_resources = {}
	--: is(seen_resources, Set(String))
	local function add_requested_resource(url, resource_type)
		--: is(url, Optional(String)); is(resource_type, OneOf("picture", "style", "font", "frame", "media"))
		--: returns()
		if url and url ~= "" and not url:find("^[dD][aA][tT][aA]:") and not seen_resources[resource_type .. url] then
			seen_resources[resource_type .. url] = true
			requested_resources[#requested_resources + 1] = { url = url, resource_type = resource_type }
		end
	end

	-- Checks what doesn't depend on the element's style.
	local function check_element(element)
		--: is(element, Element)
		--: returns()
		local attributes, name = element.attributes, element.name
		if element.element_namespace == "svg" then
			if name == "svg" then add_feature("<svg>", "", get_element_location(element), element, false) end
		elseif element.element_namespace == "math" then
			if name == "math" then for _, unsupported_feature in ipairs(formulas.find_unsupported_features(element)) do add_feature(unsupported_feature.description, "", get_element_location(unsupported_feature.element), unsupported_feature.element, false) end end
		else
			local resource_type = RESOURCE_TYPES_OF_UNSUPPORTED_ELEMENTS[name]
			if name == "script" then
				if SCRIPT_TYPES[(attributes.type or ""):lower()] then has_scripts = true end
			elseif resource_type then
				add_feature("<" .. name .. ">", "", get_element_location(element), element, false)
				if resource_type == "frame" then add_requested_resource(attributes.src, "frame") elseif resource_type == "media" then add_requested_resource(attributes.src or attributes.data, "media") end
			elseif name == "input" then
				local input_type = (attributes.type or "text"):lower()
				if not SUPPORTED_INPUT_TYPES[input_type] then add_feature('<input type="' .. input_type .. '">', "", get_element_location(element), element, false) end
				if input_type == "image" then add_requested_resource(attributes.src, "picture") end
			elseif name == "img" then
				add_requested_resource(attributes.src, "picture")
				if attributes.srcset then add_feature("srcset", "", get_element_location(element), element, false) end
				if attributes.usemap then add_feature("usemap", "", get_element_location(element), element, false) end
			elseif name == "table" then
				if attributes.rules then add_feature('<table rules="' .. attributes.rules .. '">', "", get_element_location(element), element, false) end
				if attributes.frame then add_feature('<table frame="' .. attributes.frame .. '">', "", get_element_location(element), element, false) end
			elseif name == "picture" then
				for _, node in ipairs(element.child_nodes) do
					if node.discriminator == "element" and node.name == "source" then add_feature("<source> in <picture>", "", get_element_location(node), node, false) else end
				end
			elseif name == "link" and (attributes.rel or ""):lower():find("stylesheet", 1, true) then add_requested_resource(attributes.href, "style") end
		end
	end

	local elements = { page.root }
	--: is(elements, List(Element))
	for _, element in ipairs(tree.list_descendant_elements(page.root)) do elements[#elements + 1] = element end
	local widths = { options.environment.viewport_width }
	--: is(widths, List(Number))
	if options.checks_all_widths then
		-- One width from each range between two breakpoints.
		local width_breakpoints = styles.list_width_breakpoints(sheets, options.environment)
		if #width_breakpoints > 0 then
			widths = { math.max(1, (width_breakpoints[1] or 1) - 1) }
			for i, breakpoint in ipairs(width_breakpoints) do
				widths[#widths + 1] = breakpoint
				-- For queries that only match above the breakpoint.
				local next_breakpoint = width_breakpoints[i + 1]
				if not next_breakpoint or next_breakpoint - breakpoint > 1 then widths[#widths + 1] = breakpoint + 1 end
			end
		end
	end
	local color_schemes = { options.environment.prefers_dark }
	--: is(color_schemes, List(Boolean))
	if options.checks_both_color_schemes then color_schemes = { false, true } end
	local used_font_families = {}
	--: is(used_font_families, Set(String))
	for _, width in ipairs(widths) do
		for _, prefers_dark in ipairs(color_schemes) do
			local styling = styles.create_styling(sheets, { viewport_width = width, viewport_height = options.environment.viewport_height, screen_width = math.max(width, options.environment.screen_width), screen_height = options.environment.screen_height, device_pixel_ratio = options.environment.device_pixel_ratio, prefers_dark = prefers_dark, default_font_size = options.environment.default_font_size, get_zero_width_ratio = options.environment.get_zero_width_ratio })
			local hidden_elements = {}
			--: is(hidden_elements, Set(Element))
			for _, element in ipairs(elements) do
				local parent = element.parent
				if parent and hidden_elements[parent] then hidden_elements[element] = true
				else
					local computed_style = styling.get_computed_style(element)
					local style = computed_style.style
					add_unsupported_styles(computed_style.unsupported_features, element)
					if element.name == "script" or element.name == "link" then check_element(element)
					elseif style.display ~= "none" then
						check_element(element)
						for _, family in ipairs(style.font_families) do used_font_families[family:lower()] = true end
						if style.text_transform ~= "none" and not text_transform.is_language_supported(boxes.get_language(element)) then add_feature("text-transform: " .. style.text_transform, 'lang="' .. (boxes.get_language(element) or "") .. '"', get_element_location(element), element, false) end
						for _, pseudo_element in ipairs({ "before", "after" }) do
							local pseudo_element_style = styling.get_pseudo_element_style(element, pseudo_element == "before" and "before" or "after")
							if pseudo_element_style then add_unsupported_styles(pseudo_element_style.unsupported_features, element) end
						end
						-- pages.formulas ignores styles of the elements in <math>.
						local author_declaration = element.element_namespace == "math" and element.name ~= "math" and #computed_style.unsupported_features == 0 and styling.find_author_declaration(element) or nil
						if author_declaration then add_feature(author_declaration, "<" .. element.name .. ">", get_element_location(element), element, false) end
					end
					if style.display == "none" then hidden_elements[element] = true end
				end
			end
		end
	end
	for _, font_face in ipairs(sheets.font_faces) do
		if used_font_families[font_face.family:lower()] then
			local is_embedded = false
			for _, url in ipairs(font_face.urls) do
				is_embedded = is_embedded or url:find("^[dD][aA][tT][aA]:") ~= nil
				add_requested_resource(url, "font")
			end
			-- Fonts that would have to be loaded are in requested_resources instead.
			if is_embedded then add_feature(font_face.feature.description, "", font_face.feature.location, page.root, false) end
		end
	end
	for _, unsupported_feature in ipairs(sheets.unsupported_features) do add_feature(unsupported_feature.description, unsupported_feature.condition, unsupported_feature.location, page.root, unsupported_feature.is_interactive) end
	for _, url in ipairs(sheets.missing_urls) do add_requested_resource(url, "style") end
	local function sort_by_element_count(feature_list)
		--: is(feature_list, List(FeatureUse))
		--: returns(List(FeatureUse))
		local original_positions = {}
		--: is(original_positions, Map(FeatureUse, Number))
		for i, feature in ipairs(feature_list) do original_positions[feature] = i end
		table.sort(feature_list, function(a, b)
			--: is(a, FeatureUse); is(b, FeatureUse)
			if a.element_count ~= b.element_count then return a.element_count > b.element_count end
			return (original_positions[a] or 0) < (original_positions[b] or 0)
		end)
		return feature_list
	end
	return { features = sort_by_element_count(features), interactive_features = sort_by_element_count(interactive_features), requested_resources = requested_resources, has_scripts = has_scripts }
end

-- Returns a message for the user, or nil if everything is supported.
function M.summarize(report)
	--: is(report, Report)
	--: returns(Optional(String))
	if #report.features == 0 then return nil end
	local descriptions, seen_descriptions = {}, {}
	--: is(descriptions, List(String)); is(seen_descriptions, Set(String))
	for _, feature in ipairs(report.features) do
		local description = feature.description:gsub("%s+", " ")
		if #description > 40 then description = description:sub(1, 37):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" end
		if not seen_descriptions[description] then
			seen_descriptions[description] = true
			descriptions[#descriptions + 1] = description
		end
	end
	local shown_count = math.min(3, #descriptions)
	return "Not fully supported on this page: " .. table.concat(descriptions, ", ", 1, shown_count) .. (#descriptions > shown_count and " and " .. #descriptions - shown_count .. " more" or "")
end

return M
