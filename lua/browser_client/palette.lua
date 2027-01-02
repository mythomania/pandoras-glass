-- The command palette in a page: a modal dialog, which the browser closes on Escape or the back gesture.
--
--   palette.open(browser, bridge, put_backdrop, bound, log, options) -> as presentation.open_palette. put_backdrop: of browser_client.backdrop. bound: the bindings
local bindings = require("ui.input_bindings")
local browsers = require("web.browser")
local copying = require("browser_client.copying")
local fonts = require("browser_client.fonts")
local keys = require("browser_client.key_events")
local kinds = require("backdrop.effect_interface")
local looks = require("ui.style_sheets")
local parts = require("browser_client.javascript_modules")
local presentations = require("pdog.presentation")
local sheets = require("browser_client.sheets")
local showing = require("browser_client.dom_renderer")

local M = {}

--: local Put = Function({ browsers.CSSStyleDeclaration, String, List(kinds.Effect), Number }, {})
function M.open(browser, bridge, put_backdrop, bound, log, options)
	--: is(browser, browsers.Window); is(bridge, parts.Bridge); is(put_backdrop, Put); is(bound, bindings.BindingIndex); is(log, Function({ String }, {})); is(options, presentations.PaletteOptions)
	--: returns(Optional(presentations.PaletteWindow), Optional(String))
	local document = browser.document
	local dialog, root, gone = document.createElement("dialog"), document.createElement("article"), browser.AbortController.new()
	local modal, signal = browser.HTMLDialogElement.of(dialog), gone.signal
	if not modal then return nil, "This browser doesn't support dialogs." end
	dialog.className = "palette"
	dialog.setAttribute("aria-label", options.title)
	dialog.append(root)
	document.body.append(dialog)
	local pictures = bridge.addressed(options.pictures)
	local put_on = sheets.new(browser, pictures, root)
	modal.showModal()
	showing.new(browser, bridge.native, { create_formatted_text_nodes = bridge.formatted_text_converter, root = root, prefix = "palette:", signal = signal, kept = options.ui_state, page = options.page, pictures = pictures, large = function() return nil end, drawn = function() return nil end, share = function() return 1 end, wear = function(now)
		local seen = options.get_theme()
		fonts.apply_font_styles(dialog.style, seen.font, seen.code_font)
		dialog.style.setProperty("--edge", looks.format_hex_color(seen.line))
		put_backdrop(dialog.style, "backdrop", seen.backdrop.finder, 0)
		dialog.style.setProperty("--round", seen.corner_radii_px.window .. "px")
		return put_on(now)
	end })
	dialog.listen.close(function()
		gone.abort()
		dialog.remove()
		options.on_closed(nil)
	end, { signal = signal })
	-- What is around it belongs to the dialog as well.
	dialog.listen.click(function(e) if browser.Element.of(e.target) == dialog then modal.close() end end, { signal = signal })
	dialog.listen.keydown(function(e)
		if e.isComposing then return end
		local name = bindings.input_from_key_event(keys.key_from_event(e))
		if not name or not bindings.run_bound_command(bound, options.commands, "palette", name, true, { is_button_pressed = false }) then return end
		e.preventDefault()
		e.stopPropagation()
	end, { capture = true, signal = signal })
	return { close = function() modal.close() end, allow_next_window_activation = function() end, set_clipboard = function(offered)
		if not copying.write_to_clipboard(browser, offered, false) then log("The browser didn't allow copying.") end
	end }, nil
end

return M
