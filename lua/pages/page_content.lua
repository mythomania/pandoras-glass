-- Extracts links, forms, feeds and text from the HTML of a page, and the data to submit from a filled-in form. All implementations of
-- pages.page use this.
local urls = require("net.urls")
local structured_data = require("pages.structured_data")
local html = require("pages.html")
local pages = require("pages.page")
local xml = require("net.xml")

local M = {}

-- relation: the `rel` attribute in lowercase.
--: ExtractedLink = { text = String, url = String, relation = String }
--: FormEntry = { name = String, value = String, is_hidden = Boolean }
--: FieldEntry = { discriminator = "field", field = pages.PageFormField }
--: FixedEntry = { discriminator = "fixed", entry = FormEntry }
-- form_number: the position among the forms of the page, from 1, by which a browser can find it again.
-- parts: what is submitted, in the order of the page: the user's fields and fixed entries.
--: ExtractedForm = { form_number = Number, name = String, submit_button_label = String, method = String, target_url = urls.Url, encoding_type = String, fields = List(pages.PageFormField), parts = List(OneOf(FieldEntry, FixedEntry)) }
--: PageContent = { title = String, language = String, text = String, links = List(ExtractedLink), feeds = List(pages.FeedLink), structured_data_items = List(structured_data.StructuredDataItem), forms = List(ExtractedForm) }

local IS_FEED_TYPE = { ["application/rss+xml"] = true, ["application/atom+xml"] = true, ["application/feed+json"] = true }
--: is(IS_FEED_TYPE, Set(String))

local function extract_form(element, base_url, labels_by_id, form_number)
	--: is(element, xml.XmlElement)
	--: is(base_url, urls.Url)
	--: is(labels_by_id, Map(String, String))
	--: is(form_number, Number)
	--: returns(ExtractedForm)
	local form_attributes, button_name = element.attributes, nil
	--: is(button_name, Optional(String))
	local fields, parts, radio_fields_by_name = {}, {}, {}
	--: is(fields, List(pages.PageFormField)); is(parts, List(OneOf(FieldEntry, FixedEntry))); is(radio_fields_by_name, Map(String, pages.PageFormField))
	local legend_text = ""
	local function add(field)
		--: is(field, pages.PageFormField)
		--: returns()
		fields[#fields + 1], parts[#parts + 1] = field, { discriminator = "field", field = field }
	end
	local function add_hidden(name, value)
		--: is(name, String)
		--: is(value, String)
		--: returns()
		parts[#parts + 1] = { discriminator = "fixed", entry = { name = name, value = value, is_hidden = true } }
	end
	local function visit_controls(container, label_text)
		--: is(container, xml.XmlElement)
		--: is(label_text, String)
		--: returns()
		html.visit_descendant_elements(container, function(descendant)
			local attributes = descendant.attributes
			local name, input_type = attributes.name or "", (attributes.type or "text"):lower()
			if descendant.name == "label" then
				visit_controls(descendant, html.get_visible_text(descendant))
				return true
			end
			if attributes.disabled then return false end
			local text = labels_by_id[attributes.id or ""] or (label_text ~= "" and label_text) or attributes["aria-label"] or attributes.placeholder or ""
			local field = { discriminator = "text", name = name, label = text, value = attributes.value or "", choices = {}, allows_multiple_values = false, is_required = attributes.required ~= nil, is_preselected = false } --: is(field, pages.PageFormField)
			if descendant.name == "button" and input_type ~= "button" and input_type ~= "reset" or descendant.name == "input" and (input_type == "submit" or input_type == "image") then
				-- The first submit button is the one that the Enter key activates.
				if not button_name then
					button_name = descendant.name == "button" and html.get_visible_text(descendant) or attributes.value or ""
					if name ~= "" then add_hidden(name, attributes.value or "") end
				end
			elseif descendant.name == "textarea" then
				local first_node = descendant.nodes[1]
				field.value = first_node and first_node.discriminator == "text" and first_node.text or ""
				if name ~= "" then add(field) end
			elseif descendant.name == "select" then
				field.discriminator, field.allows_multiple_values, field.value = "choice", attributes.multiple ~= nil, ""
				local first_value = nil
				--: is(first_value, Optional(String))
				html.visit_descendant_elements(descendant, function(option)
					if option.name ~= "option" then return false end
					local value = option.attributes.value or html.get_visible_text(option)
					field.choices[#field.choices + 1] = { text = html.get_visible_text(option), value = value }
					first_value = first_value or value
					if option.attributes.selected then field.value, field.is_preselected = value, true end
					return true
				end)
				if not field.is_preselected and not field.allows_multiple_values then field.value, field.is_preselected = first_value or "", first_value ~= nil end
				if name ~= "" then add(field) end
				return true
			elseif descendant.name == "input" and name ~= "" and input_type ~= "button" and input_type ~= "reset" then
				if input_type == "hidden" then
					add_hidden(name, attributes.value or "")
				elseif input_type == "radio" then
					local known_field = radio_fields_by_name[name]
					local choice_field = known_field or field
					if not known_field then choice_field.discriminator, choice_field.value, choice_field.label = "choice", "", legend_text end
					choice_field.choices[#choice_field.choices + 1] = { text = text, value = attributes.value or "on" }
					if attributes.checked then choice_field.value, choice_field.is_preselected = attributes.value or "on", true end
					if not known_field then
						radio_fields_by_name[name] = choice_field
						add(choice_field)
					end
				else
					field.discriminator = input_type == "password" and "password" or input_type == "checkbox" and "checkbox" or input_type == "file" and "file" or "text"
					if input_type == "checkbox" then field.value, field.is_preselected = attributes.value or "on", attributes.checked ~= nil end
					add(field)
				end
			elseif descendant.name == "legend" then legend_text = html.get_visible_text(descendant) end
			return false
		end)
	end
	visit_controls(element, "")
	return { form_number = form_number, name = form_attributes.name or form_attributes.id or "", submit_button_label = button_name or "", method = (form_attributes.method or "get"):upper() == "POST" and "POST" or "GET", target_url = form_attributes.action and form_attributes.action ~= "" and urls.resolve_reference(base_url, form_attributes.action) or base_url,
		encoding_type = (form_attributes.enctype or ""):lower(), fields = fields, parts = parts }
end

-- root: from a parser of pages.html.create_xml_tree_parser.
function M.extract_page_content(root, page_url)
	--: is(root, xml.XmlElement)
	--: is(page_url, urls.Url)
	--: returns(PageContent)
	local content = { title = "", language = "", text = html.get_visible_text(root), links = {}, feeds = {}, structured_data_items = structured_data.extract_items(root), forms = {} } --: is(content, PageContent)
	local base_url, labels_by_id, form_elements = page_url, {}, {}
	--: is(labels_by_id, Map(String, String)); is(form_elements, List(xml.XmlElement))
	html.visit_descendant_elements(root, function(element)
		local attributes = element.attributes
		if element.name == "base" and attributes.href then base_url = urls.resolve_reference(page_url, attributes.href) or base_url
		elseif element.name == "label" and attributes["for"] then labels_by_id[attributes["for"]] = html.get_visible_text(element) end
		return false
	end)
	html.visit_descendant_elements(root, function(element)
		local attributes = element.attributes
		local target_url = attributes.href and urls.resolve_reference(base_url, attributes.href)
		if element.name == "html" then content.language = attributes.lang or ""
		elseif element.name == "title" and content.title == "" then content.title = html.get_visible_text(element)
		elseif (element.name == "a" or element.name == "area") and target_url then
			content.links[#content.links + 1] = { text = element.name == "a" and html.get_visible_text(element) or attributes.alt or "", url = urls.serialize_url(target_url), relation = (attributes.rel or ""):lower() }
		elseif element.name == "link" and target_url and IS_FEED_TYPE[(attributes.type or ""):lower()] and (" " .. (attributes.rel or ""):lower() .. " "):find(" alternate ", 1, true) then
			content.feeds[#content.feeds + 1] = { title = attributes.title or "", url = urls.serialize_url(target_url) }
		elseif element.name == "form" then form_elements[#form_elements + 1] = element
		-- <title> in <svg> isn't the title of the page.
		elseif element.name == "svg" then return true end
		return false
	end)
	for i, form_element in ipairs(form_elements) do content.forms[i] = extract_form(form_element, base_url, labels_by_id, i) end
	return content
end

-- Returns the entries to submit. Fields without an answer keep the value that they have on the page. Returns nil and an error message if
-- an answer isn't for a field of this form or isn't one of its choices, or if a required field is empty.
function M.create_form_data(form, answers)
	--: is(form, ExtractedForm)
	--: is(answers, List(pages.Answer))
	--: returns(Optional(List(FormEntry)), Optional(String))
	local values_by_field, entries = {}, {}
	--: is(values_by_field, Map(pages.PageFormField, List(String))); is(entries, List(FormEntry))
	for _, answer in ipairs(answers) do
		local form_field = nil
		--: is(form_field, Optional(pages.PageFormField))
		for _, field in ipairs(form.fields) do if field == answer.field then form_field = field end end
		if not form_field then return nil, ("%q isn't a field of this form"):format(answer.field.name) end
		if form_field.discriminator == "file" then return nil, "uploading files isn't supported" end
		if #answer.values > 1 and not form_field.allows_multiple_values then return nil, ("only one answer fits %q"):format(form_field.name) end
		for _, value in ipairs(answer.values) do
			local is_valid = form_field.discriminator == "text" or form_field.discriminator == "password" or form_field.discriminator == "checkbox" and value == form_field.value
			for _, choice in ipairs(form_field.choices) do is_valid = is_valid or choice.value == value end
			if not is_valid then return nil, ("%q can't be chosen for %q"):format(value, form_field.name) end
		end
		values_by_field[form_field] = answer.values
	end
	for _, part in ipairs(form.parts) do
		if part.discriminator == "fixed" then
			entries[#entries + 1] = part.entry
			continue
		end
		local field = part.field
		local values = values_by_field[field]
		if not values then
			local has_some = field.discriminator == "text" or field.discriminator == "password" or field.is_preselected
			values = has_some and { field.value } or {}
		end
		if field.is_required and #(values[1] or "") == 0 then return nil, ("%q has to be filled in"):format(field.label ~= "" and field.label or field.name) end
		for _, value in ipairs(values) do entries[#entries + 1] = { name = field.name, value = value, is_hidden = false } end
	end
	return entries, nil
end

return M
