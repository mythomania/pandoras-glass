-- The command palette in a page: a modal dialog, which the browser closes on Escape or the back gesture.
--
--   palette.open(browser, bridge, put_backdrop, bound, log, options) -> as presentation.open_palette. put_backdrop: of in_page.backdrop. bound: the bindings
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local copying = require("in_page.copying")
local fonts = require("in_page.fonts")
local keys = require("in_page.keys")
local kinds = require("backdrop.kind")
local looks = require("ui.looks")
local parts = require("in_page.parts")
local presentations = require("everything.presentation")
local sheets = require("in_page.sheets")
local showing = require("in_page.showing")

local M = {}

--: local Put = Function({ browsers.Style, String, List(kinds.Effect), Number }, {})
function M.open(browser, bridge, put_backdrop, bound, log, options)
	--: is(browser, browsers.Window); is(bridge, parts.Bridge); is(put_backdrop, Put); is(bound, bindings.Bound); is(log, Function({ String }, {})); is(options, presentations.PaletteOptions)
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
	showing.new(browser, bridge.native, { root = root, prefix = "palette:", signal = signal, kept = options.kept, page = options.page, pictures = pictures, large = function() return nil end, drawn = function() return nil end, share = function() return 1 end, wear = function(now)
		local seen = options.seen()
		fonts.put(dialog.style, seen.font, seen.code_font)
		dialog.style.setProperty("--edge", looks.hex(seen.line))
		put_backdrop(dialog.style, "backdrop", seen.backdrop.finder, 0)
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
		local name = bindings.of_key(keys.of(e))
		if not name or not bindings.run(bound, options.commands, "palette", name, true, { is_held = false }) then return end
		e.preventDefault()
		e.stopPropagation()
	end, { capture = true, signal = signal })
	return { close = function() modal.close() end, pass_on = function() end, copy = function(offered)
		if not copying.offered(browser, offered, false) then log("The browser didn't allow copying.") end
	end }, nil
end
--: is_function(M.open, { browsers.Window, parts.Bridge, Put, bindings.Bound, Function({ String }, {}), presentations.PaletteOptions }, { Optional(presentations.PaletteWindow), Optional(String) })

return M
