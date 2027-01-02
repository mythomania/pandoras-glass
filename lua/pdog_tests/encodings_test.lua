-- Texts in other encodings than UTF-8 (lua/unicode/encodings.lua).
local handed = require("pdog_tests.handed")
local encodings = require("unicode.encodings")
local json = require("web.json")
local pieces = require("text.piece_tree")
local text_files = require("pdog.text_files")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

local SAMPLES = {
	{ "windows-1252", "Der Käufer hat die Größe geändert; Straße und Tür müssen geprüft werden." }, { "windows-1252", "Name;Ort\nMüller;Köln" }, { "windows-1252", "Un élève a déjà mangé à la fenêtre, où était le garçon" }, { "windows-1252", "café" }, { "windows-1252", "El niño comió piñas mañana, ¿verdad? Sí, señor." },
	{ "windows-1252", "Não há informações sobre a situação do coração" }, { "windows-1252", "It’s a “test” – don’t panic… it won’t" }, { "windows-1252", "Smørrebrød på bordet, æbler og øl" }, { "windows-1252", "price 20 € or 30 £" }, { "windows-1252", "Perché la città è più bella così" }, { "macintosh", "Der Käufer hat die Größe geändert; Straße und Tür müssen geprüft werden" },
	{ "windows-1250", "Zażółć gęślą jaźń, proszę państwa. Książka leży na stole" }, { "iso-8859-2", "Zażółć gęślą jaźń, proszę państwa. Książka leży na stole" }, { "windows-1250", "Příliš žluťoučký kůň úpěl ďábelské ódy" }, { "windows-1250", "Árvíztűrő tükörfúrógép, köszönöm szépen, hogyan működik" }, { "windows-1250", "Să ştiţi că această carte îmi place, dar şi ţara" },
	{ "windows-1251", "Привет, мир! Это обычный русский текст о погоде." }, { "windows-1251", "НАИМЕНОВАНИЕ;КОЛИЧЕСТВО;ЦЕНА" }, { "koi8-r", "Привет, мир! Это обычный русский текст о погоде." }, { "ibm866", "Привет, мир! Это обычный русский текст о погоде." }, { "iso-8859-5", "Привет, мир! Это обычный русский текст о погоде." }, { "windows-1251", "Привіт, це український текст про щось цікаве і її життя" }, { "windows-1251", "Name;Город\n1;Москва\n2;Казань" },
	{ "windows-1253", "Καλημέρα κόσμε, αυτό είναι ένα κείμενο στα ελληνικά" }, { "windows-1254", "Bugün hava çok güzel, dışarı çıkıp yürüyüş yapacağım; İstanbul'da güneşli" }, { "windows-1255", "שלום עולם, זה טקסט בעברית" }, { "windows-1256", "مرحبا بالعالم، هذا نص باللغة العربية" }, { "iso-8859-6", "مرحبا بالعالم هذا نص باللغة العربية" },
	{ "windows-1257", "Šodien ir ļoti skaista diena, un mēs ejam pa ceļu uz mežu" }, { "windows-1257", "Šiandien labai graži diena, ir mes einame į mišką žaisti" }, { "windows-874", "สวัสดีชาวโลก นี่คือข้อความภาษาไทย" },
	{ "shift_jis", "こんにちは世界。これは日本語の文章です。" }, { "shift_jis", "氏名,住所\n山田太郎,東京都千代田区\n鈴木花子,大阪府" }, { "shift_jis", "①㈱髙島屋のデータ" }, { "euc-jp", "こんにちは世界。これは日本語の文章です。" }, { "gb18030", "你好,世界。这是一个简体中文的文本文件。" }, { "gb18030", "姓名,城市\n王伟,北京\n李娜,上海" }, { "big5", "你好,世界。這是一個繁體中文的文字檔案。" }, { "big5", "姓名,城市\n陳大文,臺北\n林小明,高雄" }, { "euc-kr", "안녕하세요 세계. 이것은 한국어 텍스트입니다." }, { "euc-kr", "이름,도시\n김철수,서울\n이영희,부산" }, { "euc-kr", "똠방각하 펲시콜라 쓩" },
	{ "utf-16le", "Hello world\nsecond line" }, { "utf-16be", "Hello world, Привет\nдва слова" },
}

function T.the_encoding_is_guessed()
	for _, one in ipairs(SAMPLES) do
		local bytes = assert((encodings.encode_text(one[2], encodings.create_encoding_info(one[1]))))
		eq((encodings.decode_reversibly(bytes, one[1])), one[2], one[1])
		eq(encodings.guess_encoding(bytes, nil), one[1], one[2])
	end
	eq(encodings.guess_encoding("start \195\164\195\182 \195\188\nbro\195ken\n"), "utf-8", "UTF-8 with a damaged byte")
	-- Nothing but a sign: what Windows uses where the person is.
	eq(encodings.guess_encoding("a \149 b", "ru_RU.UTF-8"), "windows-1251")
	eq(encodings.guess_encoding("a \149 b", nil), "windows-1252")
end

-- A generator of its own, so that the same bytes come each time.
local state = 5
local function random(from, to)
	if not to then from, to = 1, from end
	state = (state * 16807) % 2147483647
	return from + state % (to - from + 1)
end

function T.any_bytes_are_the_same_again()
	for _, one in ipairs(encodings.encoding_list) do
		for n = 1, 300 do
			local bytes = {}
			for i = 1, random(0, 60) do bytes[i] = string.char(random(5) == 1 and random(32, 126) or n % 2 == 0 and random(0, 255) or random(0x80, 0xFE)) end
			bytes = table.concat(bytes)
			local text, own = encodings.decode_reversibly(bytes, one.id)
			eq(json.is_utf8(text), true, one.id)
			eq((encodings.encode_text(text, own)), bytes, one.id)
			local decoder, parts, at = encodings.create_decoder(one.id), {}, 1
			while at <= #bytes do
				local size = random(1, 9)
				parts[#parts + 1] = decoder.decode_chunk(bytes:sub(at, at + size - 1), at + size > #bytes)
				at = at + size
			end
			eq(table.concat(parts), text, one.id .. " in pieces")
		end
	end
end

function T.what_cannot_be_written()
	local _, own = encodings.decode_reversibly("M\252ller", "windows-1252")
	eq((encodings.encode_text("Möller €", own)), "M\246ller \128")
	local bytes, letter = encodings.encode_text("a → b", own)
	eq(bytes, nil) eq(letter, "→")
	-- NEC's own code for a character goes on being used in a text that has it.
	local text, nec = encodings.decode_reversibly("\237\64", "shift_jis")
	eq(text, "纊") eq((encodings.encode_text(text .. text, nec)), "\237\64\237\64") eq((encodings.encode_text(text, encodings.create_encoding_info("shift_jis"))), "\250\92")
end

-- However the bytes of a file are cut, it's the same text, and the same bytes again.
function T.a_file_in_parts()
	local function read(bytes, size, id)
		--: is(bytes, String); is(size, Number); is(id, Optional(String))
		--: returns(Optional(text_files.Read))
		local reader = text_files.reader({ id = id, is_guess = false })
		for at = 1, #bytes, size do
			local state = reader.add(bytes:sub(at, at + size - 1), at + size > #bytes)
			if state == "again" then return read(bytes, size, reader.next_id()) end
			if state == "none" then return nil end
		end
		return reader.finish()
	end
	local LINES = { "\239\187\191one é 👩\r\ntwo\r\n", "one\r\ntwo\nthree\r\n", "a\r\r\nb\r", "a\195\r\nb", "\n" }
	for _, one in ipairs(SAMPLES) do LINES[#LINES + 1] = encodings.encode_text(one[2] .. "\r\n" .. one[2] .. "\r\n", encodings.create_encoding_info(one[1])) end
	for i, bytes in ipairs(LINES) do
		local sample = SAMPLES[i - 5]
		local id = sample and sample[1] or i == 4 and "utf-8" or nil
		local text, form = text_files.read((text_files.decoded(bytes, id or "utf-8")))
		for size = 1, 7 do
			local found = assert(read(bytes, size, id))
			eq(pieces.get_text(found.content), text)
			eq(found.form.ends, form.ends)
			eq(found.form.mark, form.mark)
			eq((text_files.writer(found.content, found.form, found.written)()), bytes)
		end
	end
	eq(assert(read("plain, then f\252r", 6, nil)).id, "windows-1252")
	eq(read("a\1b", 2, nil) == nil, true)
end

return T
