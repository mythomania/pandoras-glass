-- What is behind a translucent element of the page, changed as the settings say (docs/backdrop.md).
--
--   backdrop.new(browser) -> put(style, name, list, opacity): sets the properties --NAME, for backdrop-filter, and --NAME-noise, for background-image, with --noise-size for its size. opacity: of a color that lies below the noise instead of above it;
--     0: there is none
local browsers = require("web.browser")
local effects = require("backdrop.effects")
local kinds = require("backdrop.effect_interface")

local M = {}

--: local Put = Function({ browsers.CSSStyleDeclaration, String, List(kinds.Effect), Number }, {})
-- url: the value of the CSS property, once it's drawn. waits: who wants it then.
--: Tile = { url = Optional(String), waits = List(Function({ String }, {})) }

-- Of a tile of noise, device pixels.
local SIDE = 128

function M.new(browser)
	--: is(browser, browsers.Window)
	--: returns(Put)
	-- By amount.
	local tiles = {} --: is(tiles, Map(Number, Tile))

	-- Black and white with the opacity that changes a medium gray by up to half the amount, as the noise of draw.filter does.
	local function drawn(amount, told)
		--: is(amount, Number); is(told, Function({ String }, {}))
		--: returns()
		local canvas = browser.OffscreenCanvas.new(SIDE, SIDE)
		local on = canvas.getContext("2d")
		if not on then return told("none") end
		local image, random = on.createImageData(SIDE, SIDE), browser.Uint8Array.new(browser.ArrayBuffer.new(2 * SIDE * SIDE))
		browser.crypto.getRandomValues(random)
		local data = image.data
		for i = 0, SIDE * SIDE - 1 do
			local by = ((random.at(2 * i) or 0) / 255 - 0.5) * amount
			local gray = by > 0 and 255 or 0
			data.put(4 * i, gray)
			data.put(4 * i + 1, gray)
			data.put(4 * i + 2, gray)
			-- Rounded up or down at random, since small amounts are less than one step.
			data.put(4 * i + 3, math.floor(math.min(1, 2 * math.abs(by)) * 255 + (random.at(2 * i + 1) or 0) / 256))
		end
		on.putImageData(image, 0, 0)
		canvas.convertToBlob()["then"](function(blob) told("url(" .. browser.URL.createObjectURL(blob) .. ")") end, function() told("none") end)
	end

	local function add(amount)
		--: is(amount, Number)
		--: returns(Tile)
		local tile = { url = nil, waits = {} } --: is(tile, Tile)
		tiles[amount] = tile
		drawn(amount, function(url)
			tile.url = url
			for _, one in ipairs(tile.waits) do one(url) end
			tile.waits = {}
		end)
		return tile
	end

	local function put(style, name, list, opacity)
		--: is(style, browsers.CSSStyleDeclaration); is(name, String); is(list, List(kinds.Effect)); is(opacity, Number)
		--: returns()
		style.setProperty("--" .. name, effects.css(list))
		local amount, property = math.floor(effects.noise(list) * (1 - opacity) * 1000 + 0.5) / 1000, "--" .. name .. "-noise"
		if amount == 0 then
			style.setProperty(property, "none")
			return
		end
		style.setProperty("--noise-size", SIDE / browser.devicePixelRatio .. "px")
		local tile = tiles[amount] or add(amount)
		local url = tile.url
		if url then
			style.setProperty(property, url)
			return
		end
		style.setProperty(property, "/* " .. amount .. " */ none")
		local before = style.getPropertyValue(property)
		-- Something else may have been set in the meantime.
		tile.waits[#tile.waits + 1] = function(now) if style.getPropertyValue(property) == before then style.setProperty(property, now) end end
	end
	return put
end

return M
