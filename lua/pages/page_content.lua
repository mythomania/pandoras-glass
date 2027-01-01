-- What is on a page, from its HTML: for all ways to get at one.
--
--   reading(root, address) -> Seen: { title, language, text, links, feeds, facts, forms }. root: pages.html's. address: an addresses'
--   Address
--     Links: { text, address, relation }. Forms: { name, button, method, address, media, fields, parts }: parts: what is sent, in the order
--       of the page: a field, or a Pair that goes with it
--   reading.with(form, answers) -> a list of Pairs to send, or nil and why not
local addresses = require("net.urls")
local facts_of = require("pages.structured_data")
local html = require("pages.html")
local pages = require("pages.page")
local xml = require("net.xml")

local M = {}

--: SeenLink = { text = String, address = String, relation = String }
--: Pair = { name = String, value = String, is_hidden = Boolean }
--: FormPart = { discriminator = "field", field = pages.Field }
--: Fixed = { discriminator = "fixed", pair = Pair }
-- at: by which of these a browser finds it again: the number of the form, in the order of the page
--: SeenForm = { at = Number, name = String, button = String, method = String, address = addresses.Url, media = String, fields = List(pages.Field), parts = List(OneOf(FormPart, Fixed)) }
--: Seen = { title = String, language = String, text = String, links = List(SeenLink), feeds = List(pages.Feed), facts = List(facts_of.StructuredDataItem), forms = List(SeenForm) }

local FEEDS = { ["application/rss+xml"] = true, ["application/atom+xml"] = true, ["application/feed+json"] = true }
--: is(FEEDS, Set(String))
local KINDS = { password = "secret", checkbox = "yes or no", radio = "choice", file = "file" }
--: is(KINDS, Map(String, String))

local function form_of(element, base, labels, at)
	--: is(element, xml.XmlElement)
	--: is(base, addresses.Url)
	--: is(labels, Map(String, String))
	--: is(at, Number)
	--: returns(SeenForm)
	local own, button = element.attributes, nil
	--: is(button, Optional(String))
	local fields, parts, radios = {}, {}, {}
	--: is(fields, List(pages.Field)); is(parts, List(OneOf(FormPart, Fixed))); is(radios, Map(String, pages.Field))
	local around = ""
	local function add(field)
		--: is(field, pages.Field)
		--: returns()
		fields[#fields + 1], parts[#parts + 1] = field, { discriminator = "field", field = field }
	end
	local function add_hidden(name, value)
		--: is(name, String)
		--: is(value, String)
		--: returns()
		parts[#parts + 1] = { discriminator = "fixed", pair = { name = name, value = value, is_hidden = true } }
	end
	local function look(inner, label)
		--: is(inner, xml.XmlElement)
		--: is(label, String)
		--: returns()
		html.visit_descendant_elements(inner, function(one)
			local said = one.attributes
			local name, kind = said.name or "", (said.type or "text"):lower()
			if one.name == "label" then
				look(one, html.get_visible_text(one))
				return true
			end
			if said.disabled then return false end
			local text = labels[said.id or ""] or (label ~= "" and label) or said["aria-label"] or said.placeholder or ""
			local field = { discriminator = "text", name = name, label = text, value = said.value or "", choices = {}, can_be_several = false, is_required = said.required ~= nil, is_chosen = false } --: is(field, pages.Field)
			if one.name == "button" and kind ~= "button" and kind ~= "reset" or one.name == "input" and (kind == "submit" or kind == "image") then
				-- The first is what somebody presses with the enter key.
				if not button then
					button = one.name == "button" and html.get_visible_text(one) or said.value or ""
					if name ~= "" then add_hidden(name, said.value or "") end
				end
			elseif one.name == "textarea" then
				local node = one.nodes[1]
				field.value = node and node.discriminator == "text" and node.text or ""
				if name ~= "" then add(field) end
			elseif one.name == "select" then
				field.discriminator, field.can_be_several, field.value = "choice", said.multiple ~= nil, ""
				local first = nil
				--: is(first, Optional(String))
				html.visit_descendant_elements(one, function(option)
					if option.name ~= "option" then return false end
					local value = option.attributes.value or html.get_visible_text(option)
					field.choices[#field.choices + 1] = { text = html.get_visible_text(option), value = value }
					first = first or value
					if option.attributes.selected then field.value, field.is_chosen = value, true end
					return true
				end)
				if not field.is_chosen and not field.can_be_several then field.value, field.is_chosen = first or "", first ~= nil end
				if name ~= "" then add(field) end
				return true
			elseif one.name == "input" and name ~= "" and kind ~= "button" and kind ~= "reset" then
				if kind == "hidden" then
					add_hidden(name, said.value or "")
				elseif kind == "radio" then
					local known = radios[name]
					local all = known or field
					if not known then all.discriminator, all.value, all.label = "choice", "", around end
					all.choices[#all.choices + 1] = { text = text, value = said.value or "on" }
					if said.checked then all.value, all.is_chosen = said.value or "on", true end
					if not known then
						radios[name] = all
						add(all)
					end
				else
					field.discriminator = kind == "password" and "secret" or kind == "checkbox" and "yes or no" or kind == "file" and "file" or "text"
					if kind == "checkbox" then field.value, field.is_chosen = said.value or "on", said.checked ~= nil end
					add(field)
				end
			elseif one.name == "legend" then around = html.get_visible_text(one) end
			return false
		end)
	end
	look(element, "")
	return { at = at, name = own.name or own.id or "", button = button or "", method = (own.method or "get"):upper() == "POST" and "POST" or "GET", address = own.action and own.action ~= "" and addresses.resolve_reference(base, own.action) or base,
		media = (own.enctype or ""):lower(), fields = fields, parts = parts }
end

function M.extract(root, address)
	--: is(root, xml.XmlElement)
	--: is(address, addresses.Url)
	--: returns(Seen)
	local seen = { title = "", language = "", text = html.get_visible_text(root), links = {}, feeds = {}, facts = facts_of.extract_items(root), forms = {} } --: is(seen, Seen)
	local base, labels, forms = address, {}, {}
	--: is(labels, Map(String, String)); is(forms, List(xml.XmlElement))
	html.visit_descendant_elements(root, function(one)
		local own = one.attributes
		if one.name == "base" and own.href then base = addresses.resolve_reference(address, own.href) or base
		elseif one.name == "label" and own["for"] then labels[own["for"]] = html.get_visible_text(one) end
		return false
	end)
	html.visit_descendant_elements(root, function(one)
		local own = one.attributes
		local leads_to = own.href and addresses.resolve_reference(base, own.href)
		if one.name == "html" then seen.language = own.lang or ""
		elseif one.name == "title" and seen.title == "" then seen.title = html.get_visible_text(one)
		elseif (one.name == "a" or one.name == "area") and leads_to then
			seen.links[#seen.links + 1] = { text = one.name == "a" and html.get_visible_text(one) or own.alt or "", address = addresses.serialize_url(leads_to), relation = (own.rel or ""):lower() }
		elseif one.name == "link" and leads_to and FEEDS[(own.type or ""):lower()] and (" " .. (own.rel or ""):lower() .. " "):find(" alternate ", 1, true) then
			seen.feeds[#seen.feeds + 1] = { title = own.title or "", address = addresses.serialize_url(leads_to) }
		elseif one.name == "form" then forms[#forms + 1] = one
		-- A picture of a title isn't the page's.
		elseif one.name == "svg" then return true end
		return false
	end)
	for i, one in ipairs(forms) do seen.forms[i] = form_of(one, base, labels, i) end
	return seen
end

function M.create_form_data(form, answers)
	--: is(form, SeenForm)
	--: is(answers, List(pages.Answer))
	--: returns(Optional(List(Pair)), Optional(String))
	local given, all = {}, {}
	--: is(given, Map(pages.Field, List(String))); is(all, List(Pair))
	for _, one in ipairs(answers) do
		local own = nil
		--: is(own, Optional(pages.Field))
		for _, field in ipairs(form.fields) do if field == one.field then own = field end end
		if not own then return nil, ("%q isn't a field of this form"):format(one.field.name) end
		if own.discriminator == "file" then return nil, "uploading files isn't supported" end
		if #one.values > 1 and not own.can_be_several then return nil, ("only one answer fits %q"):format(own.name) end
		for _, value in ipairs(one.values) do
			local is_fine = own.discriminator == "text" or own.discriminator == "secret" or own.discriminator == "yes or no" and value == own.value
			for _, choice in ipairs(own.choices) do is_fine = is_fine or choice.value == value end
			if not is_fine then return nil, ("%q can't be chosen for %q"):format(value, own.name) end
		end
		given[own] = one.values
	end
	for _, part in ipairs(form.parts) do
		if part.discriminator == "fixed" then
			all[#all + 1] = part.pair
			continue
		end
		local one = part.field
		local values = given[one]
		if not values then
			local has_some = one.discriminator == "text" or one.discriminator == "secret" or one.is_chosen
			values = has_some and { one.value } or {}
		end
		if one.is_required and #(values[1] or "") == 0 then return nil, ("%q has to be filled in"):format(one.label ~= "" and one.label or one.name) end
		for _, value in ipairs(values) do all[#all + 1] = { name = one.name, value = value, is_hidden = false } end
	end
	return all, nil
end

return M
