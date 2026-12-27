((call target: (identifier) @_word (arguments . (alias) @module)) (#any-of? @_word "defmodule" "defprotocol"))
((call target: (identifier) @_word (arguments . [(identifier) @function (call target: (identifier) @function) (binary_operator left: (call target: (identifier) @function))])) (#any-of? @_word "def" "defp" "defmacro" "defmacrop"))
