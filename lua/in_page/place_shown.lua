-- Whether the browser shows the place where the page is scrolled to.
--
--   place_shown.new(browser) -> look_after(), to be called when the page may have become shorter
--
-- Firefox 160 can go on showing the old place when a page gets shorter and is scrolled at the same time, on a machine that has much to do: scrollY is 0, and what is seen is the end, without the header. Presses reach nothing then, until somebody
-- scrolls. It says so itself, as visualViewport is somewhere else than the page, though nothing is enlarged.
local browsers = require("web.browser")

local M = {}

-- How long after a change it's looked for (ms).
local FOR, FIRST = 2000, 100

function M.new(browser)
	--: is(browser, browsers.Window)
	local till, root, listens = 0, browser.document.documentElement, false
	local function look()
		local seen = browser.visualViewport
		if not seen or browser.performance.now() > till then return end
		-- Not while a phone's keyboard or an enlarged page makes what is seen smaller, as it can be elsewhere then.
		if seen.scale ~= 1 or math.abs(seen.height - root.clientHeight) >= 1 or seen.offsetTop < 1 then return end
		local y = browser.scrollY
		-- It only does something about it if the page is scrolled to another place.
		browser.scrollTo(0, y > 0 and y - 1 or 1)
		browser.scrollTo(0, y)
	end
	return function()
		local seen = browser.visualViewport
		if not listens and seen then seen.listen.scroll(look) end
		listens = true
		till = browser.performance.now() + FOR
		browser.setTimeout(look, FIRST)
	end
end
--: is_function(M.new, { browsers.Window }, { Function({}, {}) })

return M
