-- Copying from a page, also over plain HTTP, where a script can't use navigator.clipboard.
--
--   copying.offered(browser, offered, with_own) -> whether the browser allowed it; true if there is no text. with_own: also the app's own types, for its other pages
local browsers = require("web.browser")
local selections = require("window.selections")

local M = {}

-- by type
local function put(browser, texts)
	--: is(browser, browsers.Window); is(texts, Map(String, String))
	local is_done = false
	local function give(e)
		--: is(e, browsers.ClipboardEvent)
		local data = e.clipboardData
		if data then for mime, text in pairs(texts) do data.setData(mime, text) end end
		e.preventDefault()
		e.stopImmediatePropagation()
		is_done = true
	end
	browser.listen.copy(give, { capture = true })
	browser.document.execCommand("copy")
	browser.unlisten.copy(give, { capture = true })
	return is_done
end
--: is_function(put, { browsers.Window, Map(String, String) }, { Boolean })

function M.offered(browser, offered, with_own)
	--: is(browser, browsers.Window); is(offered, selections.Offered); is(with_own, Boolean)
	local types, texts = {}, {} --: is(types, Map(String, Boolean)); is(texts, Map(String, String))
	for _, one in ipairs(offered.types) do types[one] = true end
	local plain = selections.text_type(types)
	for _, one in ipairs(offered.types) do
		if one == plain or with_own and one:find("/x-", 1, true) then
			offered.write(one, function(text) if text then texts[one == plain and "text/plain" or one] = text end end)
		end
	end
	if next(texts) == nil then return true end
	return put(browser, texts)
end
--: is_function(M.offered, { browsers.Window, selections.Offered, Boolean }, { Boolean })

return M
