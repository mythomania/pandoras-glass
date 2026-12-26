-- Where things are sold: finding and looking at them. Nothing can be bought here: page_address is where a person can do that.
--
--   Store: search(words, told): offers, the ones that fit best first
--   Offer: text: a line or two, or "". makers: who made it
--     price: nil: it can't be bought, or nobody said. Price.amount: what it costs now, with 0 for what is free. usual: what it costs otherwise, if it's less for now
--     look(told): more of it: Details
--   Details: text: without marks. tags: what kind of thing it is, in the store's words. released: when it came or comes out, as the store writes it, or ""
--   store.findable(tools, store) -> for finding, by words alone. store.properties_of(offer)
local amounts = require("money.amount")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Price = { amount = amounts.Amount, usual = Optional(amounts.Amount) }
--: Details = { text = results.Content(String), tags = List(String), released = String }
--: Offer = { title = String, text = String, makers = List(String), price = Optional(Price), page_address = String, look = Function({ results.Told(Details) }, { Running }) }
--: Store = { name = String, search = Function({ String, results.Told(results.Part(Offer)) }, { Running }) }

-- For impls.
function M.details(text, tags, released)
	--: is(text, String)
	--: is(tags, List(String))
	--: is(released, String)
	return { text = text, tags = tags, released = released }
end
--: is_function(M.details, { String, List(String), String }, { Details })

function M.properties_of(offer)
	--: is(offer, Offer)
	local all, price = { property.title(offer.title) }, offer.price
	--: is(all, List(property.Property))
	if offer.text ~= "" then all[#all + 1] = property.note(offer.text) end
	for _, one in ipairs(offer.makers) do all[#all + 1] = property.person(one) end
	if price then all[#all + 1] = { is = "number", name = "price " .. price.amount.currency, number = price.amount.units / 10 ^ price.amount.digits } end
	return all
end
--: is_function(M.properties_of, { Offer }, { List(property.Property) })

function M.findable(tools, store)
	--: is(tools, results.Tools)
	--: is(store, Store)
	return { find = function(wanted, told)
		if not wanted.words:find("%S") then return results.later(tools, told, results.failed("a store can only be searched for words")) end
		-- What fits the words, only the store knows, as it searches more than it shows.
		return finding.by_looking(function(told_part) return store.search(wanted.words, told_part) end, M.properties_of).find({ words = "", conditions = wanted.conditions }, told)
	end }
end
--: is_function(M.findable, { results.Tools, Store }, { finding.Findable(Offer) })

return M
