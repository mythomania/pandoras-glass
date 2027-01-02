-- ALSA's library (libasound), in a process of its own: the kernel's sound cards without a sound server. Only names are checked in this file, as it calls C; nothing but child_start.lua may load it.
-- audio_io/alsa_process.lua is the other side.
--
-- Not by its headers, as library_process/headers.lua would do it: ALSA counts memory in frames, whose size no header and no claim can say, whoever only plays has no headers, and a line has to wake up by itself.
-- The declarations are those of alsa-lib 1.2.16. Their versions in the library ("ALSA_0.9") promise that they stay.
--
-- library.call's names, with what they take and give. card: its id, which doesn't change as its number does. element: { name, index } as Fields, one of the card's simple mixer. is_recording: which direction
--   cards() -> Items of Fields: { number, id, name, is_usual, usual_device, outputs, inputs: Items of { device, name, subdevices }, playing, recording: { name, index, has_switch } or left out,
--     sources: Items of { name, index, items: texts, chosen: from 1 } }
--   level(card, is_recording, element) -> { volume, is_on }; set_volume(card, is_recording, element, volume); set_switch(card, is_recording, element, is_on); choose(card, element, item)
--   hear(hearer): it gets all that is told, each with the number of the hearer that is meant before it. Those come from the other side's own count
--   follow(hearer), unfollow(hearer): the hearer is told nothing but that something changed
--   open(name, definition, is_recording, channels, delay in ms, hearer, ports) -> { number, rate, most_samples, target_samples, subdevices, process: this one's number }. A sample is one number for each channel
--     name: such as "plughw:CARD=PCH,DEV=0". definition: what ALSA's settings would say of it, for a stream of a sound server by one of ALSA's plugins (audio_io/alsa_pcm_streams.lua); "" for a card. ports: JACK's that it is connected with, one in each line of text, or "" if it isn't JACK's. They know
--     what JACK and its card add to the delay, which the plugin doesn't
--     The hearer is told, with `at` as CLOCK_MONOTONIC in ms: "room", samples, delay, at, how many were written until then, whether the delay is all of it; "samples", bytes, count, delay, at, whether that is its whole age; "missed", samples or None;
--     "over", why
--   begin(number), rest(number): it only records in between. write(number, bytes); be_silent(number): what was written is all until the next write; set_delay(number, ms) -> target_samples; close(number)
local ffi = ...
local values = require("library_process.protocol")

local NONE = values.NONE
local FLOAT_LE, INTERLEAVED, NONBLOCK, EVENTS_ONLY = 14, 3, 1, 1
local EAGAIN, EPIPE, ESTRPIPE = -11, -32, -86
-- The first that the card has itself, as nothing here converts rates.
local RATES = { 48000, 44100, 96000, 88200, 192000, 176400, 32000, 24000, 22050, 16000, 11025, 8000 }
-- A line whose samples aren't used for so long is over: JACK's plugin (alsa-plugins 1.2.12, jack/pcm_jack.c) isn't told that the server has ended, and only stands still.
-- Only time that this process saw counts, at most SEEN_MS more between two looks than was meant: it may have waited itself.
local STUCK_MS, SEEN_MS = 2000, 200
-- A card's own memory is asked for with more than what is to be in it, so that the delay can be chosen later.
local LEAST_ROOM_MS = 500
-- How often a line looks at its card: so many times in its delay, and not more often than each ms.
local LOOKS = 4
local TOGETHER_MS = 30
-- What is written after silence goes so far ahead of where the card is: that goes on meanwhile, and would be past the first samples.
local AHEAD_MS = 5
-- How often a line that waits for its owner is looked at, only to see that it's still there.
local IDLE_LOOK_MS = 1000
-- jack/types.h: JackNoStartServer, JackCaptureLatency, JackPlaybackLatency
local ONLY_IF_RUNNING, CAPTURED, PLAYED = 1, 0, 1
-- In hundredths of dB. ALSA says SND_CTL_TLV_DB_GAIN_MUTE, -9999999, for silence.
local SILENT, PER_TENFOLD = -999999, 6000
local CHANNELS = 31
-- Which controls are the loudness of all that comes out or goes in: what is there first.
local LOUDNESS = { [false] = { "Master", "PCM", "Speaker", "Headphone", "Front", "Digital" }, [true] = { "Capture", "Mic", "Digital", "PCM" } }

ffi.cdef([[
	typedef struct { unsigned min; unsigned max; } JackRange; void *jack_client_open(const char *, int, int *, ...); void *jack_port_by_name(void *, const char *);
	void jack_port_get_latency_range(void *, int, JackRange *); unsigned jack_last_frame_time(const void *);
typedef struct AlsaPcm AlsaPcm; typedef struct AlsaInfo AlsaInfo; typedef struct AlsaSoftware AlsaSoftware; typedef struct AlsaControl AlsaControl; typedef struct AlsaCard AlsaCard;
typedef struct AlsaEvent AlsaEvent; typedef struct AlsaMixer AlsaMixer; typedef struct AlsaElement AlsaElement; typedef struct AlsaSetting AlsaSetting;
const char *snd_strerror(int);
int snd_pcm_open(AlsaPcm **, const char *, int, int); int snd_pcm_close(AlsaPcm *); int snd_pcm_start(AlsaPcm *); int snd_pcm_drop(AlsaPcm *); int snd_pcm_prepare(AlsaPcm *); int snd_pcm_recover(AlsaPcm *, int, int);
int snd_pcm_set_params(AlsaPcm *, int, int, unsigned int, unsigned int, int, unsigned int); int snd_pcm_get_params(AlsaPcm *, unsigned long *, unsigned long *);
long snd_pcm_avail(AlsaPcm *); int snd_pcm_avail_delay(AlsaPcm *, long *, long *); long snd_pcm_forward(AlsaPcm *, unsigned long);
long snd_pcm_writei(AlsaPcm *, const void *, unsigned long); long snd_pcm_readi(AlsaPcm *, void *, unsigned long);
int snd_pcm_info_malloc(AlsaInfo **); void snd_pcm_info_free(AlsaInfo *); int snd_pcm_info(AlsaPcm *, AlsaInfo *); unsigned int snd_pcm_info_get_subdevices_count(const AlsaInfo *);
const char *snd_pcm_info_get_name(const AlsaInfo *); void snd_pcm_info_set_device(AlsaInfo *, unsigned int); void snd_pcm_info_set_subdevice(AlsaInfo *, unsigned int); void snd_pcm_info_set_stream(AlsaInfo *, int);
int snd_pcm_sw_params_malloc(AlsaSoftware **); void snd_pcm_sw_params_free(AlsaSoftware *); int snd_pcm_sw_params_current(AlsaPcm *, AlsaSoftware *); int snd_pcm_sw_params(AlsaPcm *, AlsaSoftware *);
int snd_pcm_sw_params_get_boundary(const AlsaSoftware *, unsigned long *); int snd_pcm_sw_params_set_start_threshold(AlsaPcm *, AlsaSoftware *, unsigned long);
int snd_pcm_sw_params_set_stop_threshold(AlsaPcm *, AlsaSoftware *, unsigned long); int snd_pcm_sw_params_set_silence_threshold(AlsaPcm *, AlsaSoftware *, unsigned long);
int snd_pcm_sw_params_set_silence_size(AlsaPcm *, AlsaSoftware *, unsigned long);
int snd_card_next(int *); int snd_ctl_open(AlsaControl **, const char *, int); int snd_ctl_close(AlsaControl *); int snd_ctl_card_info(AlsaControl *, AlsaCard *);
int snd_ctl_card_info_malloc(AlsaCard **); void snd_ctl_card_info_free(AlsaCard *); const char *snd_ctl_card_info_get_id(const AlsaCard *); const char *snd_ctl_card_info_get_name(const AlsaCard *);
int snd_ctl_pcm_next_device(AlsaControl *, int *); int snd_ctl_pcm_info(AlsaControl *, AlsaInfo *); int snd_ctl_subscribe_events(AlsaControl *, int);
int snd_ctl_poll_descriptors(AlsaControl *, ApartWait *, unsigned int); int snd_ctl_read(AlsaControl *, AlsaEvent *); int snd_ctl_event_malloc(AlsaEvent **); void snd_ctl_event_free(AlsaEvent *);
int snd_mixer_open(AlsaMixer **, int); int snd_mixer_close(AlsaMixer *); int snd_mixer_attach(AlsaMixer *, const char *); int snd_mixer_selem_register(AlsaMixer *, void *, void *); int snd_mixer_load(AlsaMixer *);
AlsaElement *snd_mixer_first_elem(AlsaMixer *); AlsaElement *snd_mixer_elem_next(AlsaElement *); const char *snd_mixer_selem_get_name(AlsaElement *); unsigned int snd_mixer_selem_get_index(AlsaElement *);
int snd_mixer_selem_is_active(AlsaElement *); int snd_mixer_selem_is_enumerated(AlsaElement *); int snd_mixer_selem_is_enum_capture(AlsaElement *); int snd_mixer_selem_get_enum_items(AlsaElement *);
int snd_mixer_selem_get_enum_item_name(AlsaElement *, unsigned int, size_t, char *); int snd_mixer_selem_get_enum_item(AlsaElement *, int, unsigned int *); int snd_mixer_selem_set_enum_item(AlsaElement *, int, unsigned int);
int snd_config_update(void); int snd_config_load_string(AlsaSetting **, const char *, size_t); int snd_config_delete(AlsaSetting *); int snd_pcm_open_lconf(AlsaPcm **, const char *, int, int, AlsaSetting *); int snd_config_search(AlsaSetting *, const char *, AlsaSetting **); int snd_config_get_integer(const AlsaSetting *, long *); extern AlsaSetting *snd_config;
typedef struct { long seconds, nanoseconds; } AlsaTime; int alsa_time(int, AlsaTime *) __asm__("clock_gettime"); int alsa_process(void) __asm__("getpid"); int alsa_inotify(int) __asm__("inotify_init1");
int alsa_watch(int, const char *, uint32_t) __asm__("inotify_add_watch"); typedef struct { int32_t watch; uint32_t mask, cookie, size; char name[]; } AlsaNote;
]])
-- The same functions for each direction.
for _, way in ipairs({ "playback", "capture" }) do
	ffi.cdef((([[int snd_mixer_selem_has_WAY_volume(AlsaElement *); int snd_mixer_selem_has_WAY_switch(AlsaElement *); int snd_mixer_selem_has_WAY_channel(AlsaElement *, int);
	int snd_mixer_selem_get_WAY_dB_range(AlsaElement *, long *, long *); int snd_mixer_selem_get_WAY_dB(AlsaElement *, int, long *); int snd_mixer_selem_set_WAY_dB(AlsaElement *, int, long, int);
	int snd_mixer_selem_get_WAY_volume_range(AlsaElement *, long *, long *); int snd_mixer_selem_get_WAY_volume(AlsaElement *, int, long *); int snd_mixer_selem_set_WAY_volume(AlsaElement *, int, long);
	int snd_mixer_selem_get_WAY_switch(AlsaElement *, int, int *); int snd_mixer_selem_set_WAY_switch_all(AlsaElement *, int);]]):gsub("WAY", way)))
end

return function(outside)
	local library, alsa = {}, nil
	local C = ffi.C
	local lines, last, followers, teller = {}, 0, {}, nil
	local function say_to(hearer, ...) if teller then outside.ask(teller, { hearer, ... }, false) end end

	local function items(list) return { discriminator = "items", items = list } end
	local function fields(map) return { discriminator = "fields", fields = map } end
	local function fail(kind, text, code) error({ kind = kind, text = text, code = code or 0, domain = "alsa" }, 0) end
	local function words(code) return ffi.string(alsa.snd_strerror(code)) end
	local function good(code, what)
		code = tonumber(code)
		if code < 0 then fail("failed", what .. ": " .. words(code), -code) end
		return code
	end
	local time = ffi.new("AlsaTime[1]")
	local function now()
		-- CLOCK_MONOTONIC
		C.alsa_time(1, time)
		return tonumber(time[0].seconds) * 1000 + tonumber(time[0].nanoseconds) / 1e6
	end
	-- What `make` puts into a place, until `run` is over.
	local function with(kind, make, free, run)
		local place = ffi.new(kind .. " *[1]")
		good(make(place), "no memory")
		local got = { pcall(run, place[0]) }
		free(place[0])
		if not got[1] then error(got[2], 0) end
		return unpack(got, 2)
	end

	-- Cards and their controls -----------------------------------------------------------------------------------------

	local function of(way, name) return alsa["snd_mixer_selem_" .. name:gsub("WAY", way and "capture" or "playback")] end

	-- The elements of a card's mixer, as long as run is.
	local function with_mixer(card, run)
		return with("AlsaMixer", function(place) return alsa.snd_mixer_open(place, 0) end, function(mixer) alsa.snd_mixer_close(mixer) end, function(mixer)
			good(alsa.snd_mixer_attach(mixer, "hw:" .. card), "the controls of this card")
			good(alsa.snd_mixer_selem_register(mixer, nil, nil), "the controls of this card")
			good(alsa.snd_mixer_load(mixer), "the controls of this card")
			local all, element = {}, alsa.snd_mixer_first_elem(mixer)
			while element ~= nil do
				if alsa.snd_mixer_selem_is_active(element) ~= 0 then
					all[#all + 1] = { element = element, name = ffi.string(alsa.snd_mixer_selem_get_name(element)), index = tonumber(alsa.snd_mixer_selem_get_index(element)) }
				end
				element = alsa.snd_mixer_elem_next(element)
			end
			return run(all)
		end)
	end
	local function with_element(card, wanted, run)
		return with_mixer(card, function(all)
			for _, one in ipairs(all) do if one.name == wanted.fields.name and one.index == wanted.fields.index then return run(one.element) end end
			fail("failed", "this card has no " .. tostring(wanted.fields.name) .. " any more")
		end)
	end
	local function loudness(all, is_recording)
		local best, best_place
		for at, one in ipairs(all) do
			if of(is_recording, "has_WAY_volume")(one.element) ~= 0 then
				local place = 1000 + at
				for i, name in ipairs(LOUDNESS[is_recording]) do if one.name == name then place = math.min(place, i) end end
				if not best_place or place < best_place then best, best_place = one, place end
			end
		end
		return best and fields({ name = best.name, index = best.index, has_switch = of(is_recording, "has_WAY_switch")(best.element) ~= 0 }) or nil
	end
	local function sources(all)
		local list, text, chosen = {}, ffi.new("char[64]"), ffi.new("unsigned int[1]")
		for _, one in ipairs(all) do
			-- Other enumerations are effects and the like. ALSA knows which are for what is recorded by their names.
			if alsa.snd_mixer_selem_is_enumerated(one.element) ~= 0 and alsa.snd_mixer_selem_is_enum_capture(one.element) ~= 0 and one.name:find("Source") then
				local names = {}
				for i = 0, alsa.snd_mixer_selem_get_enum_items(one.element) - 1 do names[i + 1] = alsa.snd_mixer_selem_get_enum_item_name(one.element, i, 64, text) >= 0 and ffi.string(text) or "" end
				local ok = alsa.snd_mixer_selem_get_enum_item(one.element, 0, chosen) >= 0
				list[#list + 1] = fields({ name = one.name, index = one.index, items = items(names), chosen = ok and tonumber(chosen[0]) + 1 or 0 })
			end
		end
		return items(list)
	end

	-- From loudness as people hear it to what the card is told, and back. 1 is 0 dB, or the most that the card has if that is less.
	local function scale(element, is_recording)
		local least, most, value = ffi.new("long[1]"), ffi.new("long[1]"), ffi.new("long[1]")
		if of(is_recording, "get_WAY_dB_range")(element, least, most) >= 0 and most[0] > least[0] then
			local low, high = tonumber(least[0]), tonumber(most[0])
			local full = math.min(high, 0)
			return { low = low, high = high, get = function(channel)
				good(of(is_recording, "get_WAY_dB")(element, channel, value), "the volume")
				return tonumber(value[0])
			end, set = function(channel, wanted) good(of(is_recording, "set_WAY_dB")(element, channel, math.floor(wanted + 0.5), 0), "the volume") end,
				heard = function(own) return own <= SILENT and 0 or 10 ^ ((own - full) / PER_TENFOLD) end, told = function(volume) return volume <= 0 and low or full + PER_TENFOLD * math.log10(volume) end, add = true }
		end
		good(of(is_recording, "get_WAY_volume_range")(element, least, most), "the volume")
		local low, high = tonumber(least[0]), math.max(tonumber(most[0]), tonumber(least[0]) + 1)
		-- Nobody says what its steps mean.
		return { low = low, high = high, get = function(channel)
			good(of(is_recording, "get_WAY_volume")(element, channel, value), "the volume")
			return tonumber(value[0])
		end, set = function(channel, wanted) good(of(is_recording, "set_WAY_volume")(element, channel, math.floor(wanted + 0.5)), "the volume") end,
			heard = function(own) return (own - low) / (high - low) end, told = function(volume) return low + volume * (high - low) end, add = false }
	end
	local function channels_of(element, is_recording)
		local all = {}
		for channel = 0, CHANNELS do if of(is_recording, "has_WAY_channel")(element, channel) ~= 0 then all[#all + 1] = channel end end
		return all
	end

	local function usual()
		local node, value = ffi.new("AlsaSetting *[1]"), ffi.new("long[1]")
		local function setting(name) return alsa.snd_config_search(alsa.snd_config, name, node) >= 0 and alsa.snd_config_get_integer(node[0], value) >= 0 and tonumber(value[0]) or 0 end
		if alsa.snd_config_update() < 0 or alsa.snd_config == nil then return 0, 0 end
		return setting("defaults.pcm.card"), setting("defaults.pcm.device")
	end
	local function numbers()
		local all, card = {}, ffi.new("int[1]", -1)
		while alsa.snd_card_next(card) >= 0 and card[0] >= 0 do all[#all + 1] = card[0] end
		return all
	end
	local function card_of(number, usual_card, usual_device)
		return with("AlsaControl", function(place) return alsa.snd_ctl_open(place, ("hw:%d"):format(number), 0) end, function(control) alsa.snd_ctl_close(control) end, function(control)
			local own = { number = number, is_usual = number == usual_card, usual_device = usual_device }
			with("AlsaCard", alsa.snd_ctl_card_info_malloc, alsa.snd_ctl_card_info_free, function(info)
				good(alsa.snd_ctl_card_info(control, info), "this card")
				own.id, own.name = ffi.string(alsa.snd_ctl_card_info_get_id(info)), ffi.string(alsa.snd_ctl_card_info_get_name(info))
			end)
			local ways, device = { [0] = {}, {} }, ffi.new("int[1]", -1)
			with("AlsaInfo", alsa.snd_pcm_info_malloc, alsa.snd_pcm_info_free, function(info)
				while alsa.snd_ctl_pcm_next_device(control, device) >= 0 and device[0] >= 0 do
					for way = 0, 1 do
						alsa.snd_pcm_info_set_device(info, device[0])
						alsa.snd_pcm_info_set_subdevice(info, 0)
						alsa.snd_pcm_info_set_stream(info, way)
						if alsa.snd_ctl_pcm_info(control, info) >= 0 then
							ways[way][#ways[way] + 1] = fields({ device = device[0], name = ffi.string(alsa.snd_pcm_info_get_name(info)), subdevices = tonumber(alsa.snd_pcm_info_get_subdevices_count(info)) })
						end
					end
				end
			end)
			own.outputs, own.inputs = items(ways[0]), items(ways[1])
			with_mixer(own.id, function(all) own.playing, own.recording, own.sources = loudness(all, false), loudness(all, true), sources(all) end)
			return fields(own)
		end)
	end

	-- Hearing of changes -------------------------------------------------------------------------------------------------

	-- controls: by the number of the card
	local controls, notes, tell_at, event = {}, nil, nil, nil
	local function changed() tell_at = tell_at or now() + TOGETHER_MS end
	local function hear_cards()
		for number, control in pairs(controls) do
			alsa.snd_ctl_close(control.handle)
			controls[number] = nil
		end
		if next(followers) == nil then return end
		for _, number in ipairs(numbers()) do
			local place = ffi.new("AlsaControl *[1]")
			if alsa.snd_ctl_open(place, ("hw:%d"):format(number), EVENTS_ONLY) >= 0 then
				local wait = ffi.new("ApartWait[1]")
				if alsa.snd_ctl_subscribe_events(place[0], 1) >= 0 and alsa.snd_ctl_poll_descriptors(place[0], wait, 1) == 1 then controls[number] = { handle = place[0], fd = wait[0].fd } else alsa.snd_ctl_close(place[0]) end
			end
		end
	end
	local function read_notes()
		local room = ffi.new("char[4096]")
		while true do
			local count = tonumber(C.apart_read(notes, room, 4096))
			if count <= 0 then return end
			local at = 0
			while at < count do
				local note = ffi.cast("AlsaNote *", room + at)
				local name = note.size > 0 and ffi.string(note.name) or ""
				-- IN_OPEN, IN_CLOSE_WRITE, IN_CLOSE_NOWRITE: of what plays and records. We open the controls ourselves.
				local is_use = require("bit").band(note.mask, 0x38) ~= 0
				if name:find("^pcm") then changed() elseif name:find("^control") and not is_use then
					hear_cards()
					changed()
				end
				at = at + 16 + note.size
			end
		end
	end

	-- Lines ----------------------------------------------------------------------------------------------------------------

	local function tell(line, ...) say_to(line.hearer, ...) end
	local function missed(line, count) if not line.is_silent then tell(line, "missed", count) end end
	local function close(line)
		if lines[line.number] then alsa.snd_pcm_close(line.pcm) end
		lines[line.number] = nil
	end
	-- Told first: to close a line of a server that no longer answers can wait for ever. The same is then true of its other lines, which are of the same server.
	local function end_with(line, why)
		local ended = { line }
		for _, other in pairs(lines) do if other ~= line and not line.is_card then ended[#ended + 1] = other end end
		for _, one in ipairs(ended) do tell(one, "over", why) end
		for _, one in ipairs(ended) do close(one) end
	end
	local function over(line, code) end_with(line, words(code)) end

	-- JACK -----------------------------------------------------------------------------------------------------------------

	-- A client without ports, by which JACK itself is asked, as nobody else can use the plugin's. The library is the one that the plugin has loaded.
	local jack, client
	local range = ffi.new("JackRange[1]")
	local function ask_jack(line, ports)
		if not client then
			local ok, library = pcall(ffi.load, "libjack.so.0")
			if not ok then return end
			jack, client = library, library.jack_client_open("pdog", ONLY_IF_RUNNING, nil)
			if client == nil then
				client = nil
				return
			end
		end
		line.ports = {}
		for name in ports:gmatch("[^\n]+") do line.ports[#line.ports + 1] = name end
	end
	-- -> how many samples JACK and its card add, and whether that is known. For a line that isn't JACK's, ALSA knows it all.
	local function added(line)
		if not line.is_jack then return 0, true end
		local most = 0
		for _, name in ipairs(line.ports or {}) do
			local port = jack.jack_port_by_name(client, name)
			if port == nil then return 0, false end
			jack.jack_port_get_latency_range(port, line.is_recording and CAPTURED or PLAYED, range)
			most = math.max(most, range[0].max)
		end
		return most, most > 0
	end
	local avail, delay = ffi.new("long[1]"), ffi.new("long[1]")
	-- -> how many samples the card is waiting for, or has, and how many aren't heard yet or how old the newest is; or nothing if the line is over
	local function look(line)
		local code = alsa.snd_pcm_avail_delay(line.pcm, avail, delay)
		if code == EPIPE or code == ESTRPIPE then
			-- It was stopped, as after the computer slept.
			code = alsa.snd_pcm_recover(line.pcm, code, 1)
			line.is_started = false
			-- That it was begun anew isn't that it goes on.
			line.is_new = true
			if code >= 0 and line.is_recording then code = alsa.snd_pcm_start(line.pcm) end
			if code >= 0 then
				missed(line, NONE)
				code = alsa.snd_pcm_avail_delay(line.pcm, avail, delay)
			end
		end
		if code < 0 then return over(line, code) end
		return tonumber(avail[0]), math.max(tonumber(delay[0]), 0)
	end
	-- place: something that only stays the same while no sample is used. Whether that is so for too long, and then the line is over
	local function is_stuck(line, place)
		-- JACK counts on whatever its programs do.
		if line.ports then place = jack.jack_last_frame_time(client) end
		if line.is_new then line.is_new, line.place = false, place end
		local time_now = now()
		line.still_ms = place == line.place and line.still_ms + math.min(time_now - line.looked_at, line.meant_ms + SEEN_MS) or 0
		line.place, line.looked_at = place, time_now
		if line.still_ms < STUCK_MS then return false end
		end_with(line, "it doesn't go on: the sound server has ended, or the device is gone")
		return true
	end
	-- Goes on where the card is by now.
	local function skip(line, count)
		local skipped = tonumber(alsa.snd_pcm_forward(line.pcm, count))
		if skipped > 0 then missed(line, skipped) end
	end
	local function quantum(line) return math.max(math.floor(line.target / LOOKS), math.ceil(line.rate / 1000)) end

	local function look_again(line, ms) line.at, line.meant_ms = now() + ms, ms end
	local function play_on(line)
		local there, late = look(line)
		if not there then return end
		local queued = math.max(line.buffer - there, 0)
		if queued == 0 and not line.ports then line.still_ms = 0 elseif is_stuck(line, line.written - queued) then return end
		local room = line.target - queued
		-- Told once: whoever has nothing to say isn't asked again until it has written something.
		if line.is_answered then return look_again(line, IDLE_LOOK_MS) end
		if room < quantum(line) then return look_again(line, math.max((quantum(line) - room) / line.rate * 1000, 1)) end
		line.is_answered = true
		look_again(line, IDLE_LOOK_MS)
		local more, is_known = added(line)
		tell(line, "room", room, queued > 0 and late + more or 0, now(), line.written, is_known)
	end
	local function record_on(line)
		look_again(line, quantum(line) / line.rate * 1000)
		local there, age = look(line)
		if not there then return end
		if there > 0 and not line.ports then line.still_ms = 0 elseif is_stuck(line, line.place) then return end
		if there > line.buffer then
			-- What is about to be overwritten isn't read either.
			skip(line, there - math.floor(line.buffer / 2))
			there, age = look(line)
			if not there then return end
		end
		local more, is_known = added(line)
		while there > 0 do
			local wanted = math.min(there, line.room_samples)
			local got = tonumber(alsa.snd_pcm_readi(line.pcm, line.room, wanted))
			if got == EAGAIN or got == 0 then return end
			if got < 0 then return got ~= EPIPE and over(line, got) or nil end
			there = there - got
			age = math.max(age - got, 0)
			tell(line, "samples", ffi.string(line.room, got * line.frame), got, age + more, now(), is_known)
		end
	end

	local function tune(line)
		with("AlsaSoftware", alsa.snd_pcm_sw_params_malloc, alsa.snd_pcm_sw_params_free, function(software)
			local boundary = ffi.new("unsigned long[1]")
			good(alsa.snd_pcm_sw_params_current(line.pcm, software), "this line")
			good(alsa.snd_pcm_sw_params_get_boundary(software, boundary), "this line")
			-- With the first sample, and never stopped by the kernel: it plays silence when nothing is there, and counts on, so it's known how much was missed.
			good(alsa.snd_pcm_sw_params_set_start_threshold(line.pcm, software, 1), "this line")
			good(alsa.snd_pcm_sw_params_set_stop_threshold(line.pcm, software, boundary[0]), "this line")
			if not line.is_recording then
				good(alsa.snd_pcm_sw_params_set_silence_threshold(line.pcm, software, 0), "this line")
				good(alsa.snd_pcm_sw_params_set_silence_size(line.pcm, software, boundary[0]), "this line")
			end
			good(alsa.snd_pcm_sw_params(line.pcm, software), "this line")
		end)
	end
	local function target_of(line, ms) return math.max(math.min(math.floor(ms * line.rate / 1000), line.buffer), math.ceil(line.rate / 500)) end
	local function line_of(number)
		local line = lines[number]
		if not line then fail("failed", "this line is over") end
		return line
	end

	local WORDS = {
		cards = function()
			local all, card, device = {}, usual()
			-- One that goes away meanwhile is left out.
			for _, number in ipairs(numbers()) do
				local ok, own = pcall(card_of, number, card, device)
				if ok then all[#all + 1] = own end
			end
			return items(all)
		end,
		level = function(card, is_recording, element)
			return with_element(card, element, function(own)
				local scaled, volume, is_on, on = scale(own, is_recording), 0, false, ffi.new("int[1]", 1)
				for _, channel in ipairs(channels_of(own, is_recording)) do
					volume = math.max(volume, scaled.heard(scaled.get(channel)))
					if of(is_recording, "has_WAY_switch")(own) ~= 0 then good(of(is_recording, "get_WAY_switch")(own, channel, on), "the switch") end
					is_on = is_on or on[0] ~= 0
				end
				return fields({ volume = volume, is_on = is_on })
			end)
		end,
		set_volume = function(card, is_recording, element, volume)
			with_element(card, element, function(own)
				local scaled, channels = scale(own, is_recording), channels_of(own, is_recording)
				local before, loudest = {}, nil
				for _, channel in ipairs(channels) do
					before[channel] = scaled.get(channel)
					loudest = math.max(loudest or before[channel], before[channel])
				end
				local wanted = math.max(scaled.low, math.min(scaled.high, scaled.told(volume)))
				-- How loud they are compared with each other stays, where that is still known.
				for _, channel in ipairs(channels) do
					local value = wanted
					if before[channel] ~= loudest and loudest > scaled.low and loudest > SILENT then
						value = scaled.add and wanted + before[channel] - loudest or scaled.low + (wanted - scaled.low) * (before[channel] - scaled.low) / (loudest - scaled.low)
					end
					scaled.set(channel, math.max(scaled.low, value))
				end
			end)
		end,
		set_switch = function(card, is_recording, element, is_on)
			with_element(card, element, function(own) good(of(is_recording, "set_WAY_switch_all")(own, is_on and 1 or 0), "the switch") end)
		end,
		choose = function(card, element, item)
			with_element(card, element, function(own)
				good(alsa.snd_mixer_selem_set_enum_item(own, 0, item - 1), "this choice")
				-- Some cards have one for each side.
				for channel = 1, CHANNELS do if alsa.snd_mixer_selem_set_enum_item(own, channel, item - 1) < 0 then break end end
			end)
		end,
		hear = function(hearer) teller = hearer.id end,
		follow = function(hearer)
			followers[hearer.id] = true
			if not notes then
				-- IN_NONBLOCK, IN_CLOEXEC; IN_OPEN, IN_CLOSE, IN_ATTRIB, IN_CREATE, IN_DELETE
				notes = C.alsa_inotify(0x80800)
				C.alsa_watch(notes, "/dev/snd", 0x33c)
			end
			hear_cards()
		end,
		unfollow = function(hearer)
			followers[hearer.id] = nil
			if next(followers) == nil then hear_cards() end
		end,
		open = function(name, definition, is_recording, channels, ms, hearer, ports)
			local place, way, is_card = ffi.new("AlsaPcm *[1]"), is_recording and 1 or 0, definition == ""
			if is_card then good(alsa.snd_pcm_open(place, name, way, NONBLOCK), name) else
				local settings = ffi.new("AlsaSetting *[1]")
				good(alsa.snd_config_load_string(settings, definition, #definition), "the definition of " .. name)
				local code = alsa.snd_pcm_open_lconf(place, name, way, NONBLOCK, settings[0])
				alsa.snd_config_delete(settings[0])
				good(code, name)
			end
			last = last + 1
			local line = { number = last, pcm = place[0], is_recording = is_recording, hearer = hearer.id, frame = 4 * channels, is_started = false, written = 0, is_card = is_card, is_jack = ports ~= "", meant_ms = 0, still_ms = 0, looked_at = now() }
			lines[last] = line
			local ok, why = pcall(function()
				local code
				for _, rate in ipairs(RATES) do
					local function set(room_ms) return alsa.snd_pcm_set_params(line.pcm, FLOAT_LE, INTERLEAVED, channels, rate, 0, math.ceil(room_ms * 1000)) end
					code = set(is_card and math.max(ms, LEAST_ROOM_MS) or ms)
					-- JACK's plugin only has periods of a power of two, and ALSA looks for one that fits the buffer. The delay is at most what was asked for, so the next smaller one.
					if code < 0 and not is_card then code = set(2 ^ math.floor(math.log(ms * rate / 1000) / math.log(2)) / rate * 1000) end
					if code >= 0 then
						line.rate = rate
						break
					end
				end
				good(code, name)
				local buffer, period = ffi.new("unsigned long[1]"), ffi.new("unsigned long[1]")
				good(alsa.snd_pcm_get_params(line.pcm, buffer, period), name)
				line.buffer = tonumber(buffer[0])
				if line.is_jack then ask_jack(line, ports) end
				-- A server takes as much at a time as it likes, and the plugin knows how much there has to be for that.
				line.target = is_card and target_of(line, ms) or line.buffer
				tune(line)
				line.subdevices = with("AlsaInfo", alsa.snd_pcm_info_malloc, alsa.snd_pcm_info_free, function(info) return alsa.snd_pcm_info(line.pcm, info) >= 0 and tonumber(alsa.snd_pcm_info_get_subdevices_count(info)) or 1 end)
				line.room_samples = math.ceil(line.rate / 10)
				line.room = ffi.new("char[?]", line.room_samples * line.frame)
			end)
			if not ok then
				close(line)
				error(why, 0)
			end
			if not is_recording then line.at = now() end
			return fields({ number = line.number, rate = line.rate, most_samples = line.buffer, target_samples = line.target, subdevices = line.subdevices, process = C.alsa_process() })
		end,
		begin = function(number)
			local line = line_of(number)
			if line.at then return end
			good(alsa.snd_pcm_start(line.pcm), "recording")
			line.at, line.still_ms = now(), 0
		end,
		rest = function(number)
			local line = lines[number]
			if not line or not line.at then return end
			line.at = nil
			alsa.snd_pcm_drop(line.pcm)
			alsa.snd_pcm_prepare(line.pcm)
		end,
		write = function(number, bytes)
			local line = lines[number]
			-- It was told already that it's over.
			if not line then return end
			local there = look(line)
			if not there then return end
			if line.is_started and there > line.buffer then
				skip(line, there - line.buffer)
				alsa.snd_pcm_forward(line.pcm, math.min(math.ceil(AHEAD_MS * line.rate / 1000), math.floor(line.target / 2)))
			end
			line.is_silent, line.is_answered = false, false
			local from, count, sent = ffi.cast("const char *", bytes), math.floor(#bytes / line.frame), 0
			while sent < count do
				local n = tonumber(alsa.snd_pcm_writei(line.pcm, from + sent * line.frame, count - sent))
				if n == EAGAIN or n == 0 then
					-- Whoever writes was told of room for it, so the card took less than it said.
					tell(line, "missed", count - sent)
					break
				elseif n < 0 then
					n = alsa.snd_pcm_recover(line.pcm, n, 1)
					if n < 0 then return over(line, n) end
					tell(line, "missed", NONE)
				else
					sent = sent + n
				end
			end
			line.is_started, line.at, line.written = true, now(), line.written + count
		end,
		be_silent = function(number)
			local line = lines[number]
			if not line then return end
			line.is_silent = true
		end,
		set_delay = function(number, ms)
			local line = line_of(number)
			if ms * line.rate / 1000 > line.buffer then fail("failed", ("this card has only room for %d ms"):format(line.buffer / line.rate * 1000)) end
			line.target = target_of(line, ms)
			if line.at then line.at = now() end
			return line.target
		end,
		close = function(number) if lines[number] then close(lines[number]) end end,
	}

	function library.call(_, name, given, done)
		local word = WORDS[name]
		if not word then fail("wrong", "there's no " .. tostring(name)) end
		local result = word(unpack(given))
		done(result ~= nil and { result } or {})
	end
	function library.describe() fail("impossible", "this has no descriptions") end
	function library.drop() end

	function library.load(_, _, path)
		outside.lock()
		local ok, why = pcall(function() alsa = ffi.load(path) end)
		if not ok then fail("missing", tostring(why)) end
		local place = ffi.new("AlsaEvent *[1]")
		good(alsa.snd_ctl_event_malloc(place), "no memory")
		event = place[0]
		return true
	end

	local MOST = 64
	local poll = ffi.new("ApartWait[?]", MOST)
	function library.step(fd, ms)
		local at, count, heard = tell_at, 1, {}
		for _, line in pairs(lines) do if line.at and (not at or line.at < at) then at = line.at end end
		if at then
			local left = math.max(math.ceil(at - now()), 0)
			ms = ms < 0 and left or math.min(ms, left)
		end
		poll[0].fd, poll[0].events, poll[0].revents = fd, 1, 0
		if notes and next(followers) ~= nil then
			poll[1].fd, poll[1].events, poll[1].revents = notes, 1, 0
			heard[1], count = read_notes, 2
		end
		for number, control in pairs(controls) do
			if count < MOST then
				poll[count].fd, poll[count].events, poll[count].revents = control.fd, 1, 0
				heard[count] = function(events)
					-- Closed by one of those before it.
					if controls[number] ~= control then return end
					-- POLLERR, POLLHUP, POLLNVAL: the card went away.
					if events >= 8 or alsa.snd_ctl_read(control.handle, event) < 0 then hear_cards() end
					changed()
				end
				count = count + 1
			end
		end
		C.apart_wait(poll, count, ms)
		local is_there = poll[0].revents ~= 0
		for i = 1, count - 1 do if poll[i].revents ~= 0 then heard[i](poll[i].revents) end end
		local time_now, due = now(), {}
		for _, line in pairs(lines) do if line.at and line.at <= time_now then due[#due + 1] = line end end
		for _, line in ipairs(due) do if line.is_recording then record_on(line) else play_on(line) end end
		if tell_at and tell_at <= time_now then
			tell_at = nil
			for hearer in pairs(followers) do say_to(hearer) end
		end
		return is_there
	end
	return library
end
