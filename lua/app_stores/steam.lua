-- Steam's public store, without an account.
--
--   steam({ tools, connection, read_html, language, country, store_address }) -> a store.Store. connection: from services.steam_store. language: Steam's name for it, "english"
--     country: determines the prices, "DE". store_address: "https://store.steampowered.com"
local amounts = require("money.amount")
local html = require("pages.html")
local outcomes = require("services.results_from_responses")
local results = require("results")
local services = require("net.service")
local steam_store = require("services.steam_store")
local stores = require("app_stores.store")
local xml = require("net.xml")

--: Options = { tools = results.EventLoop, connection = services.Connection, read_html = Function({ String }, { xml.XmlElement }), language = String, country = String, store_address = String }

-- Steam uses hundredths for all currencies, even those without a smaller unit.
local function price_of(currency, now, usual)
	--: is(currency, String)
	--: is(now, Number)
	--: is(usual, Number)
	--: returns(stores.Price)
	return { amount = amounts.create(currency, now, 2), usual = usual > now and amounts.create(currency, usual, 2) or nil }
end

return function(options)
	--: is(options, Options)
	local connection = options.connection
	return { name = "Steam", search = function(words, told)
		return steam_store.searchStore(connection, { term = words, l = options.language, cc = options.country }, function(answer, outcome)
			if not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local all = {}
			--: is(all, List(stores.Offer))
			for i, one in ipairs(answer.items) do
				local id, price = ("%d"):format(one.id), one.price
				all[i] = { title = one.name, text = "", makers = {}, price = price and price_of(price.currency, price.final, price.initial) or nil, page_address = options.store_address .. "/app/" .. id .. "/", look = function(told_more)
					return steam_store.getAppDetails(connection, { appids = id, l = options.language, cc = options.country }, function(details, how)
						if not details then return told_more(outcomes.error_result_from_outcome(how, false)) end
						local own = details[id]
						local data = own and own.success and own.data
						if not data then return told_more(results.failed("the store has no information about it")) end
						local tags, released = {}, data.release_date
						--: is(tags, List(String))
						for _, genre in ipairs(data.genres or {}) do tags[#tags + 1] = genre.description end
						told_more(results.success(stores.details(html.get_visible_text(options.read_html(data.about_the_game or data.short_description or "")), tags, released and released.date or "")))
					end)
				end }
			end
			told(results.success_with_list_page(all, nil))
		end)
	end }
end
