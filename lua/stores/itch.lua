-- itch.io's store, through the service that its own app uses. That needs a key of an account.
--
--   itch({ tools, connection }) -> a store.Store. connection: services.itch's, with the key as "Authorization"
-- Its prices are the least that somebody has to pay; many games cost nothing, and more can be given. That there's a sale it says, but not whether the price is with it, so
-- that isn't told.
local amounts = require("money.amount")
local itch_service = require("services.itch")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")
local stores = require("stores.store")

--: Options = { tools = results.Tools, connection = services.Connection }

return function(options)
	--: is(options, Options)
	local function list(words, page, told)
		--: is(words, String)
		--: is(page, Number)
		--: is(told, results.Told(results.Part(stores.Offer)))
		return itch_service.searchGames(options.connection, { query = words, page = page }, function(answer, outcome)
			if not answer then return told(outcomes.trouble(outcome, false)) end
			local all = {}
			--: is(all, List(stores.Offer))
			for i, one in ipairs(answer.games) do
				local user, text = one.user, one.short_text or ""
				local maker = user and (user.display_name or user.username)
				local kind, released = one.classification, one.published_at or ""
				local price = nil
				--: is(price, Optional(stores.Price))
				if one.min_price or one.can_be_bought == false then price = { amount = amounts.of("USD", one.min_price or 0, 2), usual = nil } end
				all[i] = { title = one.title, text = text, makers = maker and { maker } or {}, price = price, page_address = one.url, look = function(told_more)
					-- There's no more to be had than what the search told.
					return results.later(options.tools, told_more, results.done(stores.details(text, kind and { kind } or {}, released:match("^%d+%-%d+%-%d+") or "")))
				end }
			end
			local has_more = #all > 0 and #all >= (answer.per_page or math.huge)
			told(results.part(all, has_more and function(told_more) return list(words, page + 1, told_more) end or nil))
		end)
	end
	--: is_function(list, { String, Number, results.Told(results.Part(stores.Offer)) }, { results.Running })
	return { name = "itch.io", search = function(words, told) return list(words, 1, told) end }
end
