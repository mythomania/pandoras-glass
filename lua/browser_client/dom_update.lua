-- Brings the elements of the page up to date with what ui.markup says is to be there. It changes only what is different, so a field keeps its caret, and elements that came as HTML are taken over as they are.
--
--   matching.new(browser, native) -> a Matcher. native: what it needs that is still written in JavaScript
--     matcher.match(node, wanted). matcher.match_all(parent, pieces, before): the children of parent, up to the one that they end before, or nil
--     matcher.origin(target) -> what the innermost element from there on was made from, and that element; or nil
--     matcher.leave(node): the focus leaves it
--   matching.guests: elements that somebody else has put between those of the page, and removes again
local browsers = require("web.browser")
local markup = require("ui.markup")
local weak = require("web.weak_map")

local M = {}

--: local Wanted = markup.Element
--: local Piece = markup.HtmlNode
--: local HTMLElement = browsers.HTMLElement
--: Origin = { node = browsers.Element, from = markup.ElementOrigin }
-- write(node, text): gives a field another text, which the browser can take back. put(parent, node, before): moves or inserts it, so that what it has loaded stays if the browser can do that.
--: Native = { write = Function({ HTMLElement, String }, {}), put = Function({ browsers.Element, browsers.Element, Optional(browsers.Element) }, {}) }
--: Matcher = { match = Function({ browsers.Element, Wanted }, {}), match_all = Function({ browsers.Element, List(Piece), Optional(browsers.Element) }, {}), origin = Function({ Optional(browsers.EventTarget) }, { Optional(Origin) }), leave = Function({ browsers.Element }, {}) }

local SVG = "http://www.w3.org/2000/svg"

local made = weak.create() --: is(made, weak.WeakTable(browsers.Element, Wanted))
M.foreign_elements = weak.create() --: is(M.foreign_elements, weak.WeakTable(browsers.Element, Boolean))

-- That one, or the next that isn't a guest.
local function own(node)
	--: is(node, Optional(browsers.Element))
	--: returns(Optional(browsers.Element))
	while node and M.foreign_elements.get(node) do node = node.nextElementSibling end
	return node
end

local function value_of(wanted, name)
	--: is(wanted, Optional(Wanted)); is(name, String)
	--: returns(Optional(String))
	for _, one in ipairs(wanted and wanted.attributes or {}) do if one[1] == name then return one[2] end end
	return nil
end

function M.new(browser, native)
	--: is(browser, browsers.Window); is(native, Native)
	--: returns(Matcher)
	local document = browser.document

	-- What the person can change is said by properties; the attributes are only what it begins with.
	local function set_state(node, from)
		--: is(node, browsers.Element); is(from, Optional(markup.ElementOrigin))
		--: returns()
		if not from then return end
		local input = browser.HTMLInputElement.of(node)
		if from.discriminator == "one" then
			if input then input.checked = from.key == from.choice_element.selected_key end
			return
		elseif from.discriminator ~= "thing" then return end
		local thing = from.page_element
		if thing.discriminator == "field" then
			local text, now = thing.text_field:get_text(), input and input.value
			local area = browser.HTMLTextAreaElement.of(node)
			if area then now = area.value end
			if now and now ~= text then
				-- It would get the focus right after this.
				local html_field_element = browser.HTMLElement.of(node)
				if html_field_element then
					if thing.text_field.is_focus_requested then html_field_element.focus({ preventScroll = true }) end
					native.write(html_field_element, text)
				end
			end
		elseif thing.discriminator == "check" then
			if input then
				input.checked = thing.checked_state == "true"
				input.indeterminate = thing.checked_state == "mixed"
			end
		elseif thing.discriminator == "range" then
			-- While it's dragged, it's where the pointer is.
			if input and not node.matches(":active") then input.valueAsNumber = thing.value * 100 end
		elseif thing.discriminator == "one_of" then
			local choice = browser.HTMLSelectElement.of(node)
			if choice then choice.value = thing.selected_key or "" end
		else end
	end

	local function set_attributes(node, piece, before)
		--: is(node, browsers.Element); is(piece, Wanted); is(before, Optional(Wanted))
		--: returns()
		local wanted = {} --: is(wanted, Map(String, String))
		for _, one in ipairs(piece.attributes) do wanted[one[1]] = one[2] end
		-- One that can't be pressed any more keeps the focus as long as the person leaves it there, as in a window.
		if wanted.disabled and node == document.activeElement and not node.hasAttribute("disabled") then
			wanted.disabled = nil
			wanted["aria-disabled"] = "true"
		elseif not wanted["aria-disabled"] then node.removeAttribute("aria-disabled") end
		-- Whether a dialog is open is said by showModal() and close(). And how large a plane is shown, by browser_client.planes.
		local function is_own(name)
			--: is(name, String)
			--: returns(Boolean)
			return piece.tag == "dialog" and name == "open" or piece.tag == "figure" and name == "style"
		end
		local names = {} --: is(names, List(String))
		if before then for _, one in ipairs(before.attributes) do names[#names + 1] = one[1] end else names = node.getAttributeNames() end
		for _, name in ipairs(names) do if not wanted[name] and not is_own(name) then node.removeAttribute(name) end end
		for name, value in pairs(wanted) do
			if node.getAttribute(name) ~= value and not is_own(name) then
				-- A page can forbid the attribute (CSP), but not this; and the browser writes it in a way of its own.
				local html_element = browser.HTMLElement.of(node)
				if name ~= "style" or not html_element then node.setAttribute(name, value) elseif value_of(before, name) ~= value then html_element.style.cssText = value end
			end
		end
	end

	local matcher = { match = function(_, _) end, match_all = function(_, _, _) end, origin = function(target)
		local one = browser.Element.of(target)
		while one do
			local wanted = made.get(one)
			local from = wanted and wanted.element_origin
			if from then return { node = one, from = from } end
			one = one.parentElement
		end
		return nil
	end, leave = function(node)
		if not value_of(made.get(node), "disabled") then return end
		node.removeAttribute("aria-disabled")
		node.setAttribute("disabled", "")
	end } --: is(matcher, Matcher)

	matcher.match = function(node, piece)
		--: is(node, browsers.Element); is(piece, Wanted)
		--: returns()
		local before = made.get(node)
		made.set(node, piece)
		set_attributes(node, piece, before)
		local from, is_area = piece.element_origin, piece.tag == "textarea"
		local thing = from and from.discriminator == "thing" and from.page_element or nil
		-- A text is always alone.
		local first, first_before = piece.children[1], before and before.children[1]
		if first and first.discriminator == "words" then
			-- Of a textarea, that is only what it begins with; a change of it would be one of the text, which nobody could undo.
			if node.textContent ~= first.text and not (before and is_area) then node.textContent = first.text end
		else
			if first_before and first_before.discriminator == "words" and not is_area then node.replaceChildren() else end
			-- The lines of a table are those of browser_client.table_rows, the tiles of a picture those of browser_client.image_tiles, what is in an SVG that of browser_client.planes, and what is in a document whose surface put it there (browser_client.canvas_document).
			if piece.tag == "picture" or piece.tag == "svg" or thing and thing.discriminator == "document" then return end
			if thing and thing.discriminator == "table" then matcher.match_all(node, first and { first } or {}, node.children.item(1)) else matcher.match_all(node, piece.children, nil) end
		end
		set_state(node, from)
	end

	matcher.match_all = function(parent, pieces, before)
		--: is(parent, browsers.Element); is(pieces, List(Piece)); is(before, Optional(browsers.Element))
		--: returns()
		local next_one = own(parent.firstElementChild)
		for _, piece in ipairs(pieces) do
			if piece.discriminator == "words" then error("a text stands beside elements", 0) end
			local id = value_of(piece, "id")
			local known = nil --: is(known, Optional(browsers.Element))
			if next_one and next_one ~= before and next_one.id == (id or "") then known = next_one elseif id then known = document.getElementById(id) end
			if known and known.localName ~= piece.tag then known = nil end
			local node = known or piece.tag == "svg" and document.createElementNS(SVG, "svg") or document.createElement(piece.tag)
			if not known then matcher.match(node, piece) end
			if next_one and node == next_one then next_one = own(next_one.nextElementSibling) else native.put(parent, node, next_one) end
			if known then matcher.match(node, piece) end
		end
		while next_one and next_one ~= before do
			local gone = next_one
			next_one = own(gone.nextElementSibling)
			gone.remove()
		end
	end
	return matcher
end

return M
