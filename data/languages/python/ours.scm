; Beside highlights.scm, which is as its authors have it: what it leaves out or has wrong, or in names that others use, too.
["(" ")" "[" "]" "{" "}"] @punctuation.bracket
["," "." ":" ";"] @punctuation.delimiter
(parameters (identifier) @variable.parameter)
(default_parameter name: (identifier) @variable.parameter)
(typed_parameter (identifier) @variable.parameter)
(typed_default_parameter name: (identifier) @variable.parameter)
(keyword_argument name: (identifier) @variable.parameter)
(class_definition name: (identifier) @type)
["and" "in" "is" "not" "or" "is not" "not in" "type"] @keyword
((identifier) @variable.builtin (#any-of? @variable.builtin "self" "cls"))
(call function: (attribute attribute: (identifier) @function.method))
(interpolation "{" @punctuation.special)
(interpolation "}" @punctuation.special)
