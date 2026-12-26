-- Web pages: the same tests as the site sends them and in a real browser, on a made-up site (tests/made_up_site.lua). And the HTML reader and addresses for themselves.
local addresses = require("net.addresses")
local facts_of = require("pages.facts")
local html = require("pages.html")
local json = require("web.json")
local made_up_site = require("made_up_site")
local neighbors = require("neighbors")
local support = ...
local eq = support.eq

local read_html
local function reader()
	read_html = read_html or html.reader(support.read(support.root .. "/data/net/html-entities.txt"))
	return read_html
end
local function visitor(world, port, keeps_cookies)
	return require("net.visiting")({ tools = world.tools, headers = { { "User-Agent", "made up" } }, keeps_cookies = keeps_cookies, reach_of = function(scheme, host, to) return scheme == "http" and (host == "127.0.0.1" or host == "localhost") and world.to(to) or nil end })
end

local FRONT = [[<!DOCTYPE html><html lang="en"><head><meta charset=utf-8><title>News &amp; more</title>
<link rel="alternate" type="application/atom+xml" title="All" href="feed.xml"><link rel=stylesheet href=x.css>
<meta property="og:type" content="website"><meta property="og:title" content="Made up">
<script type="application/ld+json">{"@context":"https://schema.org","@graph":[{"@type":"Event","name":"Concert","startDate":"2026-03-02T20:00:00+01:00","location":{"@type":"Place","name":"Hall"},"offers":{"price":12.5}}]}</script>
<style>p { color: red }</style></head><body><h1>Hello&nbsp;there</h1><p>One<br>two <b>three</b><p>Four <a href="../b?x=1&amp;y=2#z">the <i>other</i></a>
<div hidden>secret</div><ul><li>a<li>b</ul><table><tr><td>1<td>2<tr><td>3</table>
<div itemscope itemtype="https://schema.org/Product"><span itemprop="name">Tea</span><div itemprop="offers" itemscope itemtype="https://schema.org/Offer"><meta itemprop="price" content="3.50"></div></div>
<form action="/login" method="post" name="login"><label>User <input name="user" required></label><label for=p>Password</label><input id=p type=password name=password><input type=hidden name=token value="a&b">
<label><input type=checkbox name=stay value=yes checked> Stay</label><button>Log in</button></form>
<form action="search"><input name=q placeholder="Search" value="old"><select name=where><option value=a>Here<option value=b selected>There</select><textarea name=t>
x</textarea><input type=radio name=r value=1 checked><input type=radio name=r value=2><input type=submit name=go value=Go></form></body></html>]]

local function site(world)
	return made_up_site(world, function(request)
		local path = request.target:gsub("[?#].*$", "")
		local page = { ["Content-Type"] = "text/html; charset=utf-8" }
		if path == "/a/front" then return 200, page, FRONT end
		if path == "/b" then return 200, page, "<title>B</title><p>" .. request.target:gsub("&", "&amp;") end
		if path == "/old" then return 302, { Location = "/a/front" }, "" end
		if path == "/round" then return 302, { Location = "/round" }, "" end
		if path == "/login" then
			if request.body ~= "user=%C3%A4+b&password=s%26t&token=a%26b&stay=yes" then return 200, page, "<title>wrong</title>" .. request.body:gsub("&", "&amp;") end
			return 303, { Location = "/inside", ["Set-Cookie"] = { "session=1; Path=/; HttpOnly", "other=2; Path=/elsewhere" } }, ""
		end
		if path == "/inside" then return request.headers.cookie == "session=1" and 200 or 403, page, "<title>Inside</title>" .. (request.headers.cookie or "nobody") end
		if path == "/a/search" then return 200, page, "<title>Found</title>" .. request.target:gsub("&", "&amp;") end
		if path == "/scripted" then return 200, page, "<title>x</title><p id=a>without</p><script>setTimeout(() => { document.getElementById('a').textContent = 'by a script'; document.title = 'y' }, 50)</script>" end
		if path == "/western" then return 200, { ["Content-Type"] = "text/html; charset=iso-8859-1" }, "<title>\228</title>" end
		if path == "/busy" then return 503, page, "later" end
		return 404, page, "<title>nothing</title>"
	end)
end

local IMPLS, CHECKS = {}, {}
function IMPLS.as_sent(world)
	local own = site(world)
	return { site = own, web = require("pages.fetched")({ tools = world.tools, visitor = visitor(world, own.port, true), read = reader(), most_bytes = 1e6 }) }
end
function IMPLS.in_chromium(world)
	local own, port, home = site(world), world.port(), world.directory()
	local driver = world.serve(world.need("chromedriver", "CHROMEDRIVER"), { "--port=" .. port, "--allowed-ips=127.0.0.1" }, { "TMPDIR=" .. home.path, "XDG_RUNTIME_DIR=" .. home.path }, port)
	local described = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/webdriver.json"), 100))))
	local connection = require("net.routes").connect(world.tools, world.to(port), described.about, described.routes, { base = "", headers = {} })
	local web, close = require("pages.in_browser")({ tools = world.tools, connection = connection, read = reader(), settle_ms = 200, capabilities = json.read(([[{"alwaysMatch":{"goog:chromeOptions":{"binary":"%s",
		"args":["--headless=new","--disable-gpu","--no-first-run","--disable-dev-shm-usage","--user-data-dir=%s/profile","--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"]}}}]]):format(world.need("chromium", "CHROMIUM"), home.path)) })
	world.at_close(function() if not world.ask(close) then driver.stop() end end)
	return { site = own, web = web, runs_scripts = true }
end

local function open(world, own, path) return world.value(function(told) return own.web.open("http://127.0.0.1:" .. own.site.port .. path, told) end) end
local function why(world, own, path) return world.ask(function(told) return own.web.open("http://127.0.0.1:" .. own.site.port .. path, told) end).is end

function CHECKS.what_is_on_a_page(world, own)
	local page = open(world, own, "/old")
	eq(page.address, "http://127.0.0.1:" .. own.site.port .. "/a/front")
	eq(page.title, "News & more")
	eq(page.language, "en")
	assert(page.text:find("Hello\194\160there\nOne\ntwo three\nFour the other\na\nb\n1\t2\n3\nTea", 1, true), page.text)
	assert(not page.text:find("secret") and not page.text:find("color"), page.text)
	eq(#page.links, 1)
	eq(page.links[1].text, "the other")
	eq(page.links[1].address, "http://127.0.0.1:" .. own.site.port .. "/b?x=1&y=2#z")
	local other = world.value(page.links[1].open)
	eq(other.title, "B")
	assert(other.text:find("/b?x=1&y=2", 1, true), other.text)
	eq(page.feeds[1].title, "All")
	eq(page.feeds[1].address, "http://127.0.0.1:" .. own.site.port .. "/a/feed.xml")
	local by_kind = {}
	for _, one in ipairs(page.facts) do by_kind[one.kinds[1]] = one end
	eq(facts_of.text(by_kind.Event, "name"), "Concert")
	eq(facts_of.text(facts_of.thing(by_kind.Event, "location"), "name"), "Hall")
	eq(facts_of.text(facts_of.thing(by_kind.Event, "offers"), "price"), "12.5")
	eq(facts_of.text(by_kind.Product, "name"), "Tea")
	eq(facts_of.text(facts_of.thing(by_kind.Product, "offers"), "price"), "3.50")
	eq(facts_of.text(by_kind["og:website"], "og:title"), "Made up")
end

function CHECKS.forms(world, own)
	local page = open(world, own, "/a/front")
	eq(#page.forms, 2)
	local login, search = page.forms[1], page.forms[2]
	eq(login.name, "login")
	eq(login.button, "Log in")
	eq(#login.fields, 3)
	local user, password, stay = login.fields[1], login.fields[2], login.fields[3]
	eq(user.label .. "|" .. password.label .. "|" .. stay.label, "User|Password|Stay")
	eq(password.is .. " " .. stay.is .. " " .. tostring(stay.is_chosen), "secret yes or no true")
	eq(world.ask(function(told) return login.send({}, told) end).is, "failed")
	eq(why(world, own, "/inside"), "failed")
	local inside = world.value(function(told) return login.send({ { field = user, values = { "ä b" } }, { field = password, values = { "s&t" } } }, told) end)
	eq(inside.title, "Inside")
	eq(inside.address, "http://127.0.0.1:" .. own.site.port .. "/inside")
	eq(open(world, own, "/inside").title, "Inside")
	eq(search.fields[1].label, "Search")
	eq(search.fields[2].choices[2].text, "There")
	eq(search.fields[2].value, "b")
	eq(search.fields[3].value, "x")
	eq(#search.fields[4].choices, 2)
	eq(world.ask(function(told) return search.send({ { field = search.fields[2], values = { "c" } } }, told) end).is, "failed")
	eq(world.ask(function(told) return search.send({ { field = user, values = { "c" } } }, told) end).is, "failed")
	local found = world.value(function(told) return search.send({ { field = search.fields[1], values = { "new & old" } }, { field = search.fields[2], values = { "a" } }, { field = search.fields[4], values = { "2" } } }, told) end)
	eq(found.title, "Found")
	assert(found.text:find("/a/search?q=new+%26+old&where=a&t=x&r=2&go=Go", 1, true), found.text)
end

function CHECKS.what_does_not_come(world, own)
	eq(why(world, own, "/nothing"), "failed")
	eq(why(world, own, "/busy"), "not now")
	eq(why(world, own, "/round"), "failed")
	eq(open(world, own, "/western").title, "ä")
	eq(open(world, own, "/scripted").text, own.runs_scripts and "by a script" or "without")
	for _, text in ipairs({ "nothing", "file:///etc/passwd", "http://made-up.invalid/" }) do eq(world.ask(function(told) return own.web.open(text, told) end).is, "failed", text) end
	local result = nil
	local running = own.web.open("http://127.0.0.1:" .. own.site.port .. "/a/front", function(one) result = one end)
	running.stop()
	world.run(function() return result end)
	eq(result.is, "stopped")
	eq(open(world, own, "/a/front").title, "News & more")
	own.site.close()
	local result = why(world, own, "/a/front")
	assert(result == "not now" or own.runs_scripts, result)
end

neighbors.add_watched(IMPLS, "as_sent", require("pages.page_watched").Web, "web")
local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.reading_html_that_is_wrong()
	local read = reader()
	local function shown(element)
		local all = {}
		for _, node in ipairs(element.nodes) do all[#all + 1] = node.is == "text" and node.text or node.element.name .. "(" .. shown(node.element) .. ")" end
		return table.concat(all, " ")
	end
	for text, wanted in pairs({
		["<p>a<p>b"] = "p(a) p(b)", ["<b>a<i>b</b>c"] = "b(a i(b)) c", ["a<b"] = "a", ["a < b"] = "a  <  b", ["<img src=x>a"] = "img() a", ["<br/>a</br>"] = "br() a br()", ["<ul><li>a<ul><li>b</ul><li>c</ul>"] = "ul(li(a ul(li(b))) li(c))",
		["<select><option>a<option>b</select>c"] = "select(option(a) option(b)) c", ["<script>if (a < b) '</p>'</script>x"] = "script(if (a < b) '</p>') x", ["<!-- <p> -->a<!-->b"] = "a b", ["<!DOCTYPE html><html><body>a</body></html>"] = "html(body(a))",
		["<table><tr><td><table><tr><td>1</table><td>2</table>"] = "table(tr(td(table(tr(td(1)))) td(2)))", ["</p>a</b>"] = "a", ["<title>a &amp; <b></title>"] = "title(a & <b>)", ["<a href='x'title=\"y\">b</a>"] = "a(b)", ["<p"] = "", ["<script>a"] = "script(a)" }) do
		eq(shown(read(text)), wanted, text)
	end
	for text, wanted in pairs({ ["&auml;&#228;&#xE4;&#xe4"] = "ääää", ["&copy2026 &notit; &zothing; &"] = "©2026 ¬it; &zothing; &", ["&#128;&#0;&#99999999;"] = "€\239\191\189\239\191\189", ["&lt;b&gt;"] = "<b>", ["&NotEqualTilde;"] = "≂̸" }) do eq(html.text(read(text)), wanted, text) end
	eq(read("<a href=\"?a=1&copy=2&amp;b\" HREF=x>").nodes[1].element.attributes.href, "?a=1&copy=2&b")
	eq(html.text(read("<pre>a  b\n c</pre>d")), "a  b\n c\nd")
	-- However deep, it ends.
	eq(#html.text(read(("<div>"):rep(100000) .. "x")), 1)
	-- Whatever comes.
	local state = 7
	local pieces = { "<", ">", "</", "p", "table", "td", " ", "=", '"', "'", "a", "&", ";", "#", "!--", "-->", "script", "/", "\n", "\0", "\255" }
	for _ = 1, 300 do
		local parts = {}
		for i = 1, 60 do
			state = (state * 16807) % 2147483647
			parts[i] = pieces[state % #pieces + 1]
		end
		html.text(read(table.concat(parts)))
	end
end

-- RFC 3986, section 5.4.
function tests.addresses_within_addresses()
	local base = addresses.read("http://a/b/c/d;p?q")
	for text, wanted in pairs({ g = "http://a/b/c/g", ["./g"] = "http://a/b/c/g", ["g/"] = "http://a/b/c/g/", ["/g"] = "http://a/g", ["//g"] = "http://g/", ["?y"] = "http://a/b/c/d;p?y", ["g?y"] = "http://a/b/c/g?y", ["#s"] = "http://a/b/c/d;p?q#s", ["g?y#s"] = "http://a/b/c/g?y#s",
		[";x"] = "http://a/b/c/;x", [""] = "http://a/b/c/d;p?q", ["."] = "http://a/b/c/", ["./"] = "http://a/b/c/", [".."] = "http://a/b/", ["../g"] = "http://a/b/g", ["../.."] = "http://a/", ["../../g"] = "http://a/g", ["../../../g"] = "http://a/g", ["/./g"] = "http://a/g", ["/../g"] = "http://a/g",
		["g."] = "http://a/b/c/g.", ["..g"] = "http://a/b/c/..g", ["./../g"] = "http://a/b/g", ["g/./h"] = "http://a/b/c/g/h", ["g/../h"] = "http://a/b/c/h", ["g?y/./x"] = "http://a/b/c/g?y/./x", ["mailto:x@y"] = "mailto:x@y", ["HTTPS://A:443/x y"] = "https://a/x%20y", ["http://a:81"] = "http://a:81/" }) do
		eq(addresses.write(addresses.inside(base, text)), wanted, text)
	end
	for _, text in ipairs({ "", "a/b", "http://", "http:///x", "http://a b/", "https://[::1" }) do eq(addresses.read(text), nil, text) end
	eq(addresses.read("http://[::1]:8080/").port, 8080)
	eq(addresses.read("http://user:pass@a/").host, "a")
end

return tests
