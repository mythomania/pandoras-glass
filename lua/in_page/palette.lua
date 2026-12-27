-- The command palette in a page: a modal dialog, which the browser closes on Escape or the back gesture.
--
--   palette.open(browser, bridge, bound, log, options) -> as presentation.open_palette. bound: the bindings
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local copying = require("in_page.copying")
local fonts = require("in_page.fonts")
local looks = require("ui.looks")
local parts = require("in_page.parts")
local presentations = require("everything.presentation")

local M = {}

function M.open(browser, bridge, bound, log, options)
	--: is(browser, browsers.Window); is(bridge, parts.Bridge); is(bound, bindings.Bound); is(log, Function({ String }, {})); is(options, presentations.PaletteOptions)
	local document = browser.document
	local dialog, root, gone = document.createElement("dialog"), document.createElement("article"), browser.AbortController.new()
	local modal, signal = browser.HTMLDialogElement.of(dialog), gone.signal
	if not modal then return nil, "This browser has no dialogs." end
	dialog.className = "palette"
	dialog.setAttribute("aria-label", options.title)
	dialog.append(root)
	document.body.append(dialog)
	local put_on = bridge.sheets(options.pictures, root)
	modal.showModal()
	bridge.show({ root = root, prefix = "palette:", signal = signal, kept = options.kept, page = options.page, pictures = options.pictures, wear = function(now)
		local seen = options.seen()
		fonts.put(dialog.style, seen.font, seen.code_font)
		dialog.style.setProperty("--edge", looks.hex(seen.line))
		bridge.put_backdrop(dialog.style, "backdrop", seen.backdrop.finder, 0)
		dialog.style.setProperty("--round", seen.round.window .. "px")
		return put_on(now)
	end })
	dialog.listen.close(function()
		gone.abort()
		dialog.remove()
		options.closed(nil)
	end, { signal = signal })
	-- What is around it belongs to the dialog as well.
	dialog.listen.click(function(e) if browser.Element.of(e.target) == dialog then modal.close() end end, { signal = signal })
	dialog.listen.keydown(function(e)
		if e.isComposing then return end
		local name = bindings.of_key(bridge.key_of(e))
		if not name or not bindings.run(bound, options.commands, "palette", name, true, { is_held = false }) then return end
		e.preventDefault()
		e.stopPropagation()
	end, { capture = true, signal = signal })
	return { close = function() modal.close() end, pass_on = function() end, copy = function(offered)
		if not copying.offered(browser, offered, false) then log("The browser didn't allow copying.") end
	end }, nil
end
--: is_function(M.open, { browsers.Window, parts.Bridge, bindings.Bound, Function({ String }, {}), presentations.PaletteOptions }, { Optional(presentations.PaletteWindow), Optional(String) })

return M
