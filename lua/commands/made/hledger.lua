-- Made by lua/commands/from_manuals/typed.lua from hledger.help, hledger print.help, hledger balance.help, hledger accounts.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfHledger = { is = "hledger", words = List(String), places = List(Place) }
--: extends(OfHledger, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hledger", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHledger })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hledger", {  }, list)
	 end
	--: is_function(command.call, { List(OfHledger) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHledger })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHledger })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHledger })
	function command.conf(value) return made({ "--conf=" .. words.text(value) }, {  }) end
	--: is_function(command.conf, { String }, { OfHledger })
	function command.no_conf() return made({ "--no-conf" }, {}) end
	--: is_function(command.no_conf, {  }, { OfHledger })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfHledger })
	function command.rules(value) return made({ "--rules=" .. words.text(value) }, {  }) end
	--: is_function(command.rules, { String }, { OfHledger })
	function command.alias(value) return made({ "--alias=" .. words.text(value) }, {  }) end
	--: is_function(command.alias, { String }, { OfHledger })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfHledger })
	function command.forecast(value) if value then return made({ "--forecast=" .. words.text(value) }, {  }) end return made({ "--forecast" }, {}) end
	--: is_function(command.forecast, { Optional(String) }, { OfHledger })
	function command.ignore_assertions() return made({ "--ignore-assertions" }, {}) end
	--: is_function(command.ignore_assertions, {  }, { OfHledger })
	function command.txn_balancing(value) return made({ "--txn-balancing=" .. words.text(value) }, {  }) end
	--: is_function(command.txn_balancing, { String }, { OfHledger })
	function command.infer_costs() return made({ "--infer-costs" }, {}) end
	--: is_function(command.infer_costs, {  }, { OfHledger })
	function command.infer_equity() return made({ "--infer-equity" }, {}) end
	--: is_function(command.infer_equity, {  }, { OfHledger })
	function command.infer_market_prices() return made({ "--infer-market-prices" }, {}) end
	--: is_function(command.infer_market_prices, {  }, { OfHledger })
	function command.pivot(value) return made({ "--pivot=" .. words.text(value) }, {  }) end
	--: is_function(command.pivot, { String }, { OfHledger })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfHledger })
	function command.verbose_tags() return made({ "--verbose-tags" }, {}) end
	--: is_function(command.verbose_tags, {  }, { OfHledger })
	function command.begin(value) return made({ "--begin=" .. words.text(value) }, {  }) end
	--: is_function(command.begin, { String }, { OfHledger })
	function command.end_(value) return made({ "--end=" .. words.text(value) }, {  }) end
	--: is_function(command.end_, { String }, { OfHledger })
	function command.daily() return made({ "--daily" }, {}) end
	--: is_function(command.daily, {  }, { OfHledger })
	function command.weekly() return made({ "--weekly" }, {}) end
	--: is_function(command.weekly, {  }, { OfHledger })
	function command.monthly() return made({ "--monthly" }, {}) end
	--: is_function(command.monthly, {  }, { OfHledger })
	function command.quarterly() return made({ "--quarterly" }, {}) end
	--: is_function(command.quarterly, {  }, { OfHledger })
	function command.yearly() return made({ "--yearly" }, {}) end
	--: is_function(command.yearly, {  }, { OfHledger })
	function command.period(value) return made({ "--period=" .. words.text(value) }, {  }) end
	--: is_function(command.period, { String }, { OfHledger })
	function command.today(value) return made({ "--today=" .. words.text(value) }, {  }) end
	--: is_function(command.today, { String }, { OfHledger })
	function command.date2() return made({ "--date2" }, {}) end
	--: is_function(command.date2, {  }, { OfHledger })
	function command.unmarked() return made({ "--unmarked" }, {}) end
	--: is_function(command.unmarked, {  }, { OfHledger })
	function command.pending() return made({ "--pending" }, {}) end
	--: is_function(command.pending, {  }, { OfHledger })
	function command.cleared() return made({ "--cleared" }, {}) end
	--: is_function(command.cleared, {  }, { OfHledger })
	function command.real() return made({ "--real" }, {}) end
	--: is_function(command.real, {  }, { OfHledger })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfHledger })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfHledger })
	function command.cost() return made({ "--cost" }, {}) end
	--: is_function(command.cost, {  }, { OfHledger })
	function command.market() return made({ "--market" }, {}) end
	--: is_function(command.market, {  }, { OfHledger })
	function command.exchange(value) return made({ "--exchange=" .. words.text(value) }, {  }) end
	--: is_function(command.exchange, { String }, { OfHledger })
	function command.value(value) return made({ "--value=" .. words.text(value) }, {  }) end
	--: is_function(command.value, { String }, { OfHledger })
	function command.commodity_style(value) return made({ "--commodity-style=" .. words.text(value) }, {  }) end
	--: is_function(command.commodity_style, { String }, { OfHledger })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfHledger })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHledger })
	function command.tldr() return made({ "--tldr" }, {}) end
	--: is_function(command.tldr, {  }, { OfHledger })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfHledger })
	function command.man() return made({ "--man" }, {}) end
	--: is_function(command.man, {  }, { OfHledger })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHledger })
	function command.debug(value) if value then return made({ "--debug=" .. words.text(value) }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(String) }, { OfHledger })
	function command.pager(value) return made({ "--pager=" .. words.text(value) }, {  }) end
	--: is_function(command.pager, { String }, { OfHledger })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfHledger })
	function command.colour() return made({ "--colour" }, {}) end
	--: is_function(command.colour, {  }, { OfHledger })
	M.itself = command
end

--: OfHledgerAccounts = { is = "hledger accounts", words = List(String), places = List(Place) }
--: extends(OfHledgerAccounts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hledger accounts", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHledgerAccounts })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hledger", { "accounts" }, list)
	 end
	--: is_function(command.call, { List(OfHledgerAccounts) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHledgerAccounts })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHledgerAccounts })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHledgerAccounts })
	function command.used() return made({ "--used" }, {}) end
	--: is_function(command.used, {  }, { OfHledgerAccounts })
	function command.declared() return made({ "--declared" }, {}) end
	--: is_function(command.declared, {  }, { OfHledgerAccounts })
	function command.undeclared() return made({ "--undeclared" }, {}) end
	--: is_function(command.undeclared, {  }, { OfHledgerAccounts })
	function command.unused() return made({ "--unused" }, {}) end
	--: is_function(command.unused, {  }, { OfHledgerAccounts })
	function command.find() return made({ "--find" }, {}) end
	--: is_function(command.find, {  }, { OfHledgerAccounts })
	function command.directives() return made({ "--directives" }, {}) end
	--: is_function(command.directives, {  }, { OfHledgerAccounts })
	function command.locations() return made({ "--locations" }, {}) end
	--: is_function(command.locations, {  }, { OfHledgerAccounts })
	function command.types() return made({ "--types" }, {}) end
	--: is_function(command.types, {  }, { OfHledgerAccounts })
	function command.flat() return made({ "--flat" }, {}) end
	--: is_function(command.flat, {  }, { OfHledgerAccounts })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfHledgerAccounts })
	function command.drop(value) return made({ "--drop=" .. words.number(value) }, {  }) end
	--: is_function(command.drop, { Number }, { OfHledgerAccounts })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfHledgerAccounts })
	function command.rules(value) return made({ "--rules=" .. words.text(value) }, {  }) end
	--: is_function(command.rules, { String }, { OfHledgerAccounts })
	function command.alias(value) return made({ "--alias=" .. words.text(value) }, {  }) end
	--: is_function(command.alias, { String }, { OfHledgerAccounts })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfHledgerAccounts })
	function command.forecast(value) if value then return made({ "--forecast=" .. words.text(value) }, {  }) end return made({ "--forecast" }, {}) end
	--: is_function(command.forecast, { Optional(String) }, { OfHledgerAccounts })
	function command.ignore_assertions() return made({ "--ignore-assertions" }, {}) end
	--: is_function(command.ignore_assertions, {  }, { OfHledgerAccounts })
	function command.txn_balancing(value) return made({ "--txn-balancing=" .. words.text(value) }, {  }) end
	--: is_function(command.txn_balancing, { String }, { OfHledgerAccounts })
	function command.infer_costs() return made({ "--infer-costs" }, {}) end
	--: is_function(command.infer_costs, {  }, { OfHledgerAccounts })
	function command.infer_equity() return made({ "--infer-equity" }, {}) end
	--: is_function(command.infer_equity, {  }, { OfHledgerAccounts })
	function command.infer_market_prices() return made({ "--infer-market-prices" }, {}) end
	--: is_function(command.infer_market_prices, {  }, { OfHledgerAccounts })
	function command.pivot(value) return made({ "--pivot=" .. words.text(value) }, {  }) end
	--: is_function(command.pivot, { String }, { OfHledgerAccounts })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfHledgerAccounts })
	function command.verbose_tags() return made({ "--verbose-tags" }, {}) end
	--: is_function(command.verbose_tags, {  }, { OfHledgerAccounts })
	function command.begin(value) return made({ "--begin=" .. words.text(value) }, {  }) end
	--: is_function(command.begin, { String }, { OfHledgerAccounts })
	function command.end_(value) return made({ "--end=" .. words.text(value) }, {  }) end
	--: is_function(command.end_, { String }, { OfHledgerAccounts })
	function command.daily() return made({ "--daily" }, {}) end
	--: is_function(command.daily, {  }, { OfHledgerAccounts })
	function command.weekly() return made({ "--weekly" }, {}) end
	--: is_function(command.weekly, {  }, { OfHledgerAccounts })
	function command.monthly() return made({ "--monthly" }, {}) end
	--: is_function(command.monthly, {  }, { OfHledgerAccounts })
	function command.quarterly() return made({ "--quarterly" }, {}) end
	--: is_function(command.quarterly, {  }, { OfHledgerAccounts })
	function command.yearly() return made({ "--yearly" }, {}) end
	--: is_function(command.yearly, {  }, { OfHledgerAccounts })
	function command.period(value) return made({ "--period=" .. words.text(value) }, {  }) end
	--: is_function(command.period, { String }, { OfHledgerAccounts })
	function command.today(value) return made({ "--today=" .. words.text(value) }, {  }) end
	--: is_function(command.today, { String }, { OfHledgerAccounts })
	function command.date2() return made({ "--date2" }, {}) end
	--: is_function(command.date2, {  }, { OfHledgerAccounts })
	function command.unmarked() return made({ "--unmarked" }, {}) end
	--: is_function(command.unmarked, {  }, { OfHledgerAccounts })
	function command.pending() return made({ "--pending" }, {}) end
	--: is_function(command.pending, {  }, { OfHledgerAccounts })
	function command.cleared() return made({ "--cleared" }, {}) end
	--: is_function(command.cleared, {  }, { OfHledgerAccounts })
	function command.real() return made({ "--real" }, {}) end
	--: is_function(command.real, {  }, { OfHledgerAccounts })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfHledgerAccounts })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfHledgerAccounts })
	function command.cost() return made({ "--cost" }, {}) end
	--: is_function(command.cost, {  }, { OfHledgerAccounts })
	function command.market() return made({ "--market" }, {}) end
	--: is_function(command.market, {  }, { OfHledgerAccounts })
	function command.exchange(value) return made({ "--exchange=" .. words.text(value) }, {  }) end
	--: is_function(command.exchange, { String }, { OfHledgerAccounts })
	function command.value(value) return made({ "--value=" .. words.text(value) }, {  }) end
	--: is_function(command.value, { String }, { OfHledgerAccounts })
	function command.commodity_style(value) return made({ "--commodity-style=" .. words.text(value) }, {  }) end
	--: is_function(command.commodity_style, { String }, { OfHledgerAccounts })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfHledgerAccounts })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHledgerAccounts })
	function command.tldr() return made({ "--tldr" }, {}) end
	--: is_function(command.tldr, {  }, { OfHledgerAccounts })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfHledgerAccounts })
	function command.man() return made({ "--man" }, {}) end
	--: is_function(command.man, {  }, { OfHledgerAccounts })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHledgerAccounts })
	function command.debug(value) if value then return made({ "--debug=" .. words.text(value) }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(String) }, { OfHledgerAccounts })
	function command.pager(value) return made({ "--pager=" .. words.text(value) }, {  }) end
	--: is_function(command.pager, { String }, { OfHledgerAccounts })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfHledgerAccounts })
	function command.colour() return made({ "--colour" }, {}) end
	--: is_function(command.colour, {  }, { OfHledgerAccounts })
	M.accounts = command
end

--: OfHledgerBalance = { is = "hledger balance", words = List(String), places = List(Place) }
--: extends(OfHledgerBalance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hledger balance", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHledgerBalance })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hledger", { "balance" }, list)
	 end
	--: is_function(command.call, { List(OfHledgerBalance) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHledgerBalance })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHledgerBalance })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHledgerBalance })
	function command.sum() return made({ "--sum" }, {}) end
	--: is_function(command.sum, {  }, { OfHledgerBalance })
	function command.valuechange() return made({ "--valuechange" }, {}) end
	--: is_function(command.valuechange, {  }, { OfHledgerBalance })
	function command.gain() return made({ "--gain" }, {}) end
	--: is_function(command.gain, {  }, { OfHledgerBalance })
	function command.budget(value) if value then return made({ "--budget=" .. words.text(value) }, {  }) end return made({ "--budget" }, {}) end
	--: is_function(command.budget, { Optional(String) }, { OfHledgerBalance })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfHledgerBalance })
	function command.change() return made({ "--change" }, {}) end
	--: is_function(command.change, {  }, { OfHledgerBalance })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfHledgerBalance })
	function command.historical() return made({ "--historical" }, {}) end
	--: is_function(command.historical, {  }, { OfHledgerBalance })
	function command.flat() return made({ "--flat" }, {}) end
	--: is_function(command.flat, {  }, { OfHledgerBalance })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfHledgerBalance })
	function command.drop(value) return made({ "--drop=" .. words.number(value) }, {  }) end
	--: is_function(command.drop, { Number }, { OfHledgerBalance })
	function command.declared() return made({ "--declared" }, {}) end
	--: is_function(command.declared, {  }, { OfHledgerBalance })
	function command.average() return made({ "--average" }, {}) end
	--: is_function(command.average, {  }, { OfHledgerBalance })
	function command.row_total() return made({ "--row-total" }, {}) end
	--: is_function(command.row_total, {  }, { OfHledgerBalance })
	function command.summary_only() return made({ "--summary-only" }, {}) end
	--: is_function(command.summary_only, {  }, { OfHledgerBalance })
	function command.no_total() return made({ "--no-total" }, {}) end
	--: is_function(command.no_total, {  }, { OfHledgerBalance })
	function command.no_elide() return made({ "--no-elide" }, {}) end
	--: is_function(command.no_elide, {  }, { OfHledgerBalance })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfHledgerBalance })
	function command.sort_amount() return made({ "--sort-amount" }, {}) end
	--: is_function(command.sort_amount, {  }, { OfHledgerBalance })
	function command.percent() return made({ "--percent" }, {}) end
	--: is_function(command.percent, {  }, { OfHledgerBalance })
	function command.related() return made({ "--related" }, {}) end
	--: is_function(command.related, {  }, { OfHledgerBalance })
	function command.invert() return made({ "--invert" }, {}) end
	--: is_function(command.invert, {  }, { OfHledgerBalance })
	function command.transpose() return made({ "--transpose" }, {}) end
	--: is_function(command.transpose, {  }, { OfHledgerBalance })
	function command.layout(value) return made({ "--layout=" .. words.text(value) }, {  }) end
	--: is_function(command.layout, { String }, { OfHledgerBalance })
	function command.base_url(value) return made({ "--base-url=" .. words.text(value) }, {  }) end
	--: is_function(command.base_url, { String }, { OfHledgerBalance })
	function command.output_format(value) return made({ "--output-format=" .. words.text(value) }, {  }) end
	--: is_function(command.output_format, { String }, { OfHledgerBalance })
	function command.output_file(value) return made({ "--output-file=" .. value.path }, { value }) end
	--: is_function(command.output_file, { Place }, { OfHledgerBalance })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfHledgerBalance })
	function command.rules(value) return made({ "--rules=" .. words.text(value) }, {  }) end
	--: is_function(command.rules, { String }, { OfHledgerBalance })
	function command.alias(value) return made({ "--alias=" .. words.text(value) }, {  }) end
	--: is_function(command.alias, { String }, { OfHledgerBalance })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfHledgerBalance })
	function command.forecast(value) if value then return made({ "--forecast=" .. words.text(value) }, {  }) end return made({ "--forecast" }, {}) end
	--: is_function(command.forecast, { Optional(String) }, { OfHledgerBalance })
	function command.ignore_assertions() return made({ "--ignore-assertions" }, {}) end
	--: is_function(command.ignore_assertions, {  }, { OfHledgerBalance })
	function command.txn_balancing(value) return made({ "--txn-balancing=" .. words.text(value) }, {  }) end
	--: is_function(command.txn_balancing, { String }, { OfHledgerBalance })
	function command.infer_costs() return made({ "--infer-costs" }, {}) end
	--: is_function(command.infer_costs, {  }, { OfHledgerBalance })
	function command.infer_equity() return made({ "--infer-equity" }, {}) end
	--: is_function(command.infer_equity, {  }, { OfHledgerBalance })
	function command.infer_market_prices() return made({ "--infer-market-prices" }, {}) end
	--: is_function(command.infer_market_prices, {  }, { OfHledgerBalance })
	function command.pivot(value) return made({ "--pivot=" .. words.text(value) }, {  }) end
	--: is_function(command.pivot, { String }, { OfHledgerBalance })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfHledgerBalance })
	function command.verbose_tags() return made({ "--verbose-tags" }, {}) end
	--: is_function(command.verbose_tags, {  }, { OfHledgerBalance })
	function command.begin(value) return made({ "--begin=" .. words.text(value) }, {  }) end
	--: is_function(command.begin, { String }, { OfHledgerBalance })
	function command.end_(value) return made({ "--end=" .. words.text(value) }, {  }) end
	--: is_function(command.end_, { String }, { OfHledgerBalance })
	function command.daily() return made({ "--daily" }, {}) end
	--: is_function(command.daily, {  }, { OfHledgerBalance })
	function command.weekly() return made({ "--weekly" }, {}) end
	--: is_function(command.weekly, {  }, { OfHledgerBalance })
	function command.monthly() return made({ "--monthly" }, {}) end
	--: is_function(command.monthly, {  }, { OfHledgerBalance })
	function command.quarterly() return made({ "--quarterly" }, {}) end
	--: is_function(command.quarterly, {  }, { OfHledgerBalance })
	function command.yearly() return made({ "--yearly" }, {}) end
	--: is_function(command.yearly, {  }, { OfHledgerBalance })
	function command.period(value) return made({ "--period=" .. words.text(value) }, {  }) end
	--: is_function(command.period, { String }, { OfHledgerBalance })
	function command.today(value) return made({ "--today=" .. words.text(value) }, {  }) end
	--: is_function(command.today, { String }, { OfHledgerBalance })
	function command.date2() return made({ "--date2" }, {}) end
	--: is_function(command.date2, {  }, { OfHledgerBalance })
	function command.unmarked() return made({ "--unmarked" }, {}) end
	--: is_function(command.unmarked, {  }, { OfHledgerBalance })
	function command.pending() return made({ "--pending" }, {}) end
	--: is_function(command.pending, {  }, { OfHledgerBalance })
	function command.cleared() return made({ "--cleared" }, {}) end
	--: is_function(command.cleared, {  }, { OfHledgerBalance })
	function command.real() return made({ "--real" }, {}) end
	--: is_function(command.real, {  }, { OfHledgerBalance })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfHledgerBalance })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfHledgerBalance })
	function command.cost() return made({ "--cost" }, {}) end
	--: is_function(command.cost, {  }, { OfHledgerBalance })
	function command.market() return made({ "--market" }, {}) end
	--: is_function(command.market, {  }, { OfHledgerBalance })
	function command.exchange(value) return made({ "--exchange=" .. words.text(value) }, {  }) end
	--: is_function(command.exchange, { String }, { OfHledgerBalance })
	function command.value(value) return made({ "--value=" .. words.text(value) }, {  }) end
	--: is_function(command.value, { String }, { OfHledgerBalance })
	function command.commodity_style(value) return made({ "--commodity-style=" .. words.text(value) }, {  }) end
	--: is_function(command.commodity_style, { String }, { OfHledgerBalance })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfHledgerBalance })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHledgerBalance })
	function command.tldr() return made({ "--tldr" }, {}) end
	--: is_function(command.tldr, {  }, { OfHledgerBalance })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfHledgerBalance })
	function command.man() return made({ "--man" }, {}) end
	--: is_function(command.man, {  }, { OfHledgerBalance })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHledgerBalance })
	function command.debug(value) if value then return made({ "--debug=" .. words.text(value) }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(String) }, { OfHledgerBalance })
	function command.pager(value) return made({ "--pager=" .. words.text(value) }, {  }) end
	--: is_function(command.pager, { String }, { OfHledgerBalance })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfHledgerBalance })
	function command.colour() return made({ "--colour" }, {}) end
	--: is_function(command.colour, {  }, { OfHledgerBalance })
	function command._11_00(value) return made({ "-11.00", words.text(value) }, {  }) end
	--: is_function(command._11_00, { String }, { OfHledgerBalance })
	M.balance = command
end

--: OfHledgerPrint = { is = "hledger print", words = List(String), places = List(Place) }
--: extends(OfHledgerPrint, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hledger print", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHledgerPrint })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hledger", { "print" }, list)
	 end
	--: is_function(command.call, { List(OfHledgerPrint) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHledgerPrint })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHledgerPrint })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHledgerPrint })
	function command.explicit() return made({ "--explicit" }, {}) end
	--: is_function(command.explicit, {  }, { OfHledgerPrint })
	function command.invert() return made({ "--invert" }, {}) end
	--: is_function(command.invert, {  }, { OfHledgerPrint })
	function command.locations() return made({ "--locations" }, {}) end
	--: is_function(command.locations, {  }, { OfHledgerPrint })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfHledgerPrint })
	function command.new() return made({ "--new" }, {}) end
	--: is_function(command.new, {  }, { OfHledgerPrint })
	function command.round(value) return made({ "--round=" .. words.text(value) }, {  }) end
	--: is_function(command.round, { String }, { OfHledgerPrint })
	function command.base_url(value) return made({ "--base-url=" .. words.text(value) }, {  }) end
	--: is_function(command.base_url, { String }, { OfHledgerPrint })
	function command.output_format(value) return made({ "--output-format=" .. words.text(value) }, {  }) end
	--: is_function(command.output_format, { String }, { OfHledgerPrint })
	function command.output_file(value) return made({ "--output-file=" .. value.path }, { value }) end
	--: is_function(command.output_file, { Place }, { OfHledgerPrint })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfHledgerPrint })
	function command.rules(value) return made({ "--rules=" .. words.text(value) }, {  }) end
	--: is_function(command.rules, { String }, { OfHledgerPrint })
	function command.alias(value) return made({ "--alias=" .. words.text(value) }, {  }) end
	--: is_function(command.alias, { String }, { OfHledgerPrint })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfHledgerPrint })
	function command.forecast(value) if value then return made({ "--forecast=" .. words.text(value) }, {  }) end return made({ "--forecast" }, {}) end
	--: is_function(command.forecast, { Optional(String) }, { OfHledgerPrint })
	function command.ignore_assertions() return made({ "--ignore-assertions" }, {}) end
	--: is_function(command.ignore_assertions, {  }, { OfHledgerPrint })
	function command.txn_balancing(value) return made({ "--txn-balancing=" .. words.text(value) }, {  }) end
	--: is_function(command.txn_balancing, { String }, { OfHledgerPrint })
	function command.infer_costs() return made({ "--infer-costs" }, {}) end
	--: is_function(command.infer_costs, {  }, { OfHledgerPrint })
	function command.infer_equity() return made({ "--infer-equity" }, {}) end
	--: is_function(command.infer_equity, {  }, { OfHledgerPrint })
	function command.infer_market_prices() return made({ "--infer-market-prices" }, {}) end
	--: is_function(command.infer_market_prices, {  }, { OfHledgerPrint })
	function command.pivot(value) return made({ "--pivot=" .. words.text(value) }, {  }) end
	--: is_function(command.pivot, { String }, { OfHledgerPrint })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfHledgerPrint })
	function command.verbose_tags() return made({ "--verbose-tags" }, {}) end
	--: is_function(command.verbose_tags, {  }, { OfHledgerPrint })
	function command.begin(value) return made({ "--begin=" .. words.text(value) }, {  }) end
	--: is_function(command.begin, { String }, { OfHledgerPrint })
	function command.end_(value) return made({ "--end=" .. words.text(value) }, {  }) end
	--: is_function(command.end_, { String }, { OfHledgerPrint })
	function command.daily() return made({ "--daily" }, {}) end
	--: is_function(command.daily, {  }, { OfHledgerPrint })
	function command.weekly() return made({ "--weekly" }, {}) end
	--: is_function(command.weekly, {  }, { OfHledgerPrint })
	function command.monthly() return made({ "--monthly" }, {}) end
	--: is_function(command.monthly, {  }, { OfHledgerPrint })
	function command.quarterly() return made({ "--quarterly" }, {}) end
	--: is_function(command.quarterly, {  }, { OfHledgerPrint })
	function command.yearly() return made({ "--yearly" }, {}) end
	--: is_function(command.yearly, {  }, { OfHledgerPrint })
	function command.period(value) return made({ "--period=" .. words.text(value) }, {  }) end
	--: is_function(command.period, { String }, { OfHledgerPrint })
	function command.today(value) return made({ "--today=" .. words.text(value) }, {  }) end
	--: is_function(command.today, { String }, { OfHledgerPrint })
	function command.date2() return made({ "--date2" }, {}) end
	--: is_function(command.date2, {  }, { OfHledgerPrint })
	function command.unmarked() return made({ "--unmarked" }, {}) end
	--: is_function(command.unmarked, {  }, { OfHledgerPrint })
	function command.pending() return made({ "--pending" }, {}) end
	--: is_function(command.pending, {  }, { OfHledgerPrint })
	function command.cleared() return made({ "--cleared" }, {}) end
	--: is_function(command.cleared, {  }, { OfHledgerPrint })
	function command.real() return made({ "--real" }, {}) end
	--: is_function(command.real, {  }, { OfHledgerPrint })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfHledgerPrint })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfHledgerPrint })
	function command.cost() return made({ "--cost" }, {}) end
	--: is_function(command.cost, {  }, { OfHledgerPrint })
	function command.market() return made({ "--market" }, {}) end
	--: is_function(command.market, {  }, { OfHledgerPrint })
	function command.exchange(value) return made({ "--exchange=" .. words.text(value) }, {  }) end
	--: is_function(command.exchange, { String }, { OfHledgerPrint })
	function command.value(value) return made({ "--value=" .. words.text(value) }, {  }) end
	--: is_function(command.value, { String }, { OfHledgerPrint })
	function command.commodity_style(value) return made({ "--commodity-style=" .. words.text(value) }, {  }) end
	--: is_function(command.commodity_style, { String }, { OfHledgerPrint })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfHledgerPrint })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHledgerPrint })
	function command.tldr() return made({ "--tldr" }, {}) end
	--: is_function(command.tldr, {  }, { OfHledgerPrint })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfHledgerPrint })
	function command.man() return made({ "--man" }, {}) end
	--: is_function(command.man, {  }, { OfHledgerPrint })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHledgerPrint })
	function command.debug(value) if value then return made({ "--debug=" .. words.text(value) }, {  }) end return made({ "--debug" }, {}) end
	--: is_function(command.debug, { Optional(String) }, { OfHledgerPrint })
	function command.pager(value) return made({ "--pager=" .. words.text(value) }, {  }) end
	--: is_function(command.pager, { String }, { OfHledgerPrint })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfHledgerPrint })
	function command.colour() return made({ "--colour" }, {}) end
	--: is_function(command.colour, {  }, { OfHledgerPrint })
	M.print = command
end

return M
