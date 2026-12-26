-- Where things are sold: finding and looking at them. Nothing can be bought here: page_address is where a person can do that.
--
--   Store: search(words, told): offers, the ones that fit best first
--   Offer: text: a line or two, or "". makers: who made it
--     price: nil: it can't be bought, or nobody said. Price.amount: what it costs now, with 0 for what is free. usual: what it costs otherwise, if it's less for now
--     look(told): more of it: Details
--   Details: text: without marks. tags: what kind of thing it is, in the store's words. released: when it came or comes out, as the store writes it, or ""
--   store.findable(tools, store) -> for finding by what is in a text; without that a store can't be asked. store.properties_of(offer) -> its properties and what is unread: "text", that of its Details
local amounts = require("money.amount")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Price = { amount = amounts.Amount, usual = Optional(amounts.Amount) }
--: Details = { text = results.Content(String), tags = List(String), released = String }
--: Offer = { title = String, text = String, makers = List(String), price = Optional(Price), page_address = String, look = results.ReadOnly(Function({ results.Told(Details) }, { Running })) }
--: Store = { name = String, search = results.ReadOnly(Function({ String, results.Told(results.Part(Offer)) }, { Running })) }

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
	local text = { name = property.names.text, read = function(told)
		return offer.look(function(looked) if looked.is == "done" then told(results.done(looked.value.text)) else told(looked) end end)
	end }
	--: is(text, property.UnreadText)
	return all, { text }
end
--: is_function(M.properties_of, { Offer }, { List(property.Property), Optional(List(property.UnreadText)) })

function M.findable(tools, store)
	--: is(tools, results.Tools)
	--: is(store, Store)
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.Told(results.Part(Offer)))
		local words, rest = {}, {}
		--: is(words, List(String)); is(rest, List(property.Condition))
		for _, one in ipairs(conditions) do
			local is_all_asked = false
			if one.is == "text has" or one.is == "text is" then
				words[#words + 1] = one.text
				-- What fits without saying where, only the store knows, as it searches more than it shows.
				is_all_asked = one.is == "text has" and not one.name
			else is_all_asked = false end
			if not is_all_asked then rest[#rest + 1] = one end
		end
		local asked = table.concat(words, " ")
		if not asked:find("%S") then return results.later(tools, told, results.failed("a store can only be searched for a text")) end
		return finding.by_asking(function(told_part) return store.search(asked, told_part) end, function(_, offer, _, next_) return next_(M.properties_of(offer)) end).find(rest, told)
	end }
end
--: is_function(M.findable, { results.Tools, Store }, { finding.Findable(Offer) })

return M
