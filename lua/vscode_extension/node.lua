-- The types of what Node has for every module (its globalThis), under its names, and no code. web/browser.lua says how such calls are compiled.
-- Only what is used is here: https://nodejs.org/api/globals.html
--
local vscode = require("vscode_extension.vscode")

-- An Uint8Array; also a Buffer, which is one
--: Bytes = { length = Number, at = Function({ Number }, { Optional(Number) }), subarray = Function({ Number, Number }, { Bytes }), set = Function({ Bytes, Number }, {}) }
--: Arrays = { new = Function({ Number }, { Bytes }) }
--: Encoder = { encode = Function({ String }, { Bytes }) }
--: Encoders = { new = Function({}, { Encoder }) }
--: Decoder = { decode = Function({ Bytes }, { String }) }
--: Decoders = { new = Function({}, { Decoder }) }
-- new(begin): begin(resolve) is called at once
--: function Promises(T) return { new = Function({ Function({ Function({ T }, {}) }, {}) }, { vscode.Thenable(T) }) } end
-- The same globalThis, for promises of one type
--: function Promising(T) return { Promise = Promises(T) } end
--: Global = { Uint8Array = Arrays, TextEncoder = Encoders, TextDecoder = Decoders }
return {}
