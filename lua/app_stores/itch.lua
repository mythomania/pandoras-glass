-- itch.io's store, through the API of its own app. It requires the API key of an account.
--
--   itch({ tools, connection }) -> a store.Store. connection: from services.itch, with the key as "Authorization"
-- Prices are minimum prices; many games are free, and buyers can pay more. The API says whether there is a sale, but not whether the price already includes it, so
-- sales aren't reported.
local amounts = require("money.amount")
local itch_service = require("services.itch")
local outcomes = require("services.results_from_responses")
local results = require("results")
local services = require("net.service")
local stores = require("app_stores.store")

--: Options = { tools = results.EventLoop, connection = services.Connection }

return function(options)
	--: is(options, Options)
	local function list(words, page, told)
		--: is(words, String)
		--: is(page, Number)
		--: is(told, results.ResultCallback(results.ListPage(stores.Offer)))
		--: returns(results.Operation)
		return itch_service.searchGames(options.connection, { query = words, page = page }, function(answer, outcome)
			if not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local all = {}
			--: is(all, List(stores.Offer))
			for i, one in ipairs(answer.games) do
				local user, text = one.user, one.short_text or ""
				local maker = user and (user.display_name or user.username)
				local kind, released = one.classification, one.published_at or ""
				local price = nil
				--: is(price, Optional(stores.Price))
				if one.min_price or one.can_be_bought == false then price = { amount = amounts.create("USD", one.min_price or 0, 2), usual = nil } end
				all[i] = { title = one.title, text = text, makers = maker and { maker } or {}, price = price, page_address = one.url, look = function(told_more)
					-- The API has no details beyond the search result.
					return results.deliver_later(options.tools, told_more, results.success(stores.details(text, kind and { kind } or {}, released:match("^%d+%-%d+%-%d+") or "")))
				end }
			end
			local has_more = #all > 0 and #all >= (answer.per_page or math.huge)
			told(results.success_with_list_page(all, has_more and function(told_more) return list(words, page + 1, told_more) end or nil))
		end)
	end
	return { name = "itch.io", search = function(words, told) return list(words, 1, told) end }
end
