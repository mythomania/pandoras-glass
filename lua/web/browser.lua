-- The types of what a page gets from its browser, for modules that only run in one. It's what the browser itself has, under the same names, and no code: a module is handed `window` (or what it needs of it) as a parameter.
-- check/javascript/browser.lua says how calls of these are compiled:
--   Class.new(...): new Class(...). Class.of(value): the value if it's an instance of that class, or else nil
--   node.listen.click(hear, how): node.addEventListener("click", hear, how), so that each event has its own type. node.unlisten.click(hear): removes it
--   null becomes nil. A function can only be called on its object, not kept
-- Only what is used is here. What browsers have, and where it can be null: the IDL of the standards (https://github.com/w3c/webref); which event is of which class is only in their prose.

--: Style = { background = String, colorScheme = String, setProperty = Function({ String, String }, {}), removeProperty = Function({ String }, {}) }
--: Listening = { capture = Optional(Boolean), once = Optional(Boolean), passive = Optional(Boolean) }
--: Event = { defaultPrevented = Boolean, target = Optional(EventTarget), preventDefault = Function({}, {}) }
--: MouseEvent = { defaultPrevented = Boolean, target = Optional(EventTarget), preventDefault = Function({}, {}), ctrlKey = Boolean, metaKey = Boolean, shiftKey = Boolean, altKey = Boolean }
--: EventTarget = {}
--: NodeEvents = { click = Function({ Function({ MouseEvent }, {}), Optional(Listening) }, {}) }
--: Element = { role = Optional(String), textContent = Optional(String), closest = Function({ String }, { Optional(Element) }), getAttribute = Function({ String }, { Optional(String) }), append = Function({ Element }, {}), remove = Function({}, {}), listen = NodeEvents }
--: Root = { style = Style }
--: Elements = { of = Function({ Optional(EventTarget) }, { Optional(Element) }) }
--: Document = { title = String, body = Element, documentElement = Root, querySelector = Function({ String }, { Optional(Element) }), createElement = Function({ String }, { Element }), listen = NodeEvents }

--: Location = { search = String, pathname = String }
--: History = { pushState = Function({ Optional(String), String, String }, {}), replaceState = Function({ Optional(String), String, String }, {}) }
--: Storage = { getItem = Function({ String }, { Optional(String) }), setItem = Function({ String, String }, {}), removeItem = Function({ String }, {}) }
--: Clock = { now = Function({}, { Number }) }
--: Navigator = { language = String }

--: MediaEvents = { change = Function({ Function({ Event }, {}), Optional(Listening) }, {}) }
--: MediaQuery = { matches = Boolean, listen = MediaEvents }

--: Blob = { size = Number, type = String }
--: BlobOptions = { type = Optional(String) }
--: Blobs = { new = Function({ List(String), Optional(BlobOptions) }, { Blob }) }
--: Urls = { createObjectURL = Function({ Blob }, { String }) }

-- Months count from 0.
--: Date = { getTime = Function({}, { Number }), getFullYear = Function({}, { Number }), getMonth = Function({}, { Number }), getDate = Function({}, { Number }), getHours = Function({}, { Number }), getMinutes = Function({}, { Number }), getSeconds = Function({}, { Number }) }
-- One of now without arguments.
--: Dates = { new = Function({ Rest(Number) }, { Date }) }
--: Format = { format = Function({ Number }, { String }) }
--: NumberOptions = { style = Optional(String), unit = Optional(String), unitDisplay = Optional(String), maximumFractionDigits = Optional(Number) }
--: Numbers = { new = Function({ Optional(String), Optional(NumberOptions) }, { Format }) }
--: DateOptions = { dateStyle = Optional(String), timeStyle = Optional(String) }
--: DateFormats = { new = Function({ Optional(String), Optional(DateOptions) }, { Format }) }
--: Intl = { NumberFormat = Numbers, DateTimeFormat = DateFormats }

--: Timer = {}
--: Console = { warn = Function({ String }, {}) }
-- key: nil if all was removed.
--: StorageEvent = { key = Optional(String) }
--: WindowEvents = { storage = Function({ Function({ StorageEvent }, {}), Optional(Listening) }, {}), pagehide = Function({ Function({ Event }, {}), Optional(Listening) }, {}), popstate = Function({ Function({ Event }, {}), Optional(Listening) }, {}) }
--: Window = { document = Document, location = Location, history = History, sessionStorage = Storage, localStorage = Storage, performance = Clock, navigator = Navigator, console = Console, listen = WindowEvents,
--:   Element = Elements, Blob = Blobs, URL = Urls, Date = Dates, Intl = Intl,
--:   matchMedia = Function({ String }, { MediaQuery }), confirm = Function({ String }, { Boolean }), encodeURI = Function({ String }, { String }), decodeURIComponent = Function({ String }, { String }),
--:   setTimeout = Function({ Function({}, {}), Number }, { Timer }), clearTimeout = Function({ Optional(Timer) }, {}) }

return {}
