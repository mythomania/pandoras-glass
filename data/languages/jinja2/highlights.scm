; Written for the grammar of rhi-zone/normalize, which has none. Whatever of a statement or an expression isn't named below is its braces, as the grammar has no nodes for these.
[
  (expression_statement) (raw_statement) (extends_statement) (include_statement) (import_statement) (from_statement) (set_statement)
  (do_statement) (debug_statement) (block_statement) (for_statement) (if_statement) (elif_clause) (else_clause) (for_else) (macro_statement)
  (call_statement) (filter_block_statement) (set_block_statement) (with_statement) (autoescape_statement) (trans_statement) (pluralize_clause)
] @punctuation.special
; What is between them belongs to another language, or is only a text.
(content) @none

(identifier) @variable
[
  "raw" "endraw" "extends" "include" "ignore" "missing" "with" "without" "context" "import" "as" "from" "set" "endset" "do" "debug" "block" "scoped"
  "endblock" "for" "in" "if" "endfor" "elif" "else" "endif" "macro" "endmacro" "call" "endcall" "filter" "endfilter" "endwith" "autoescape"
  "endautoescape" "trans" "endtrans" "pluralize" "and" "or" "not" "is"
] @keyword
(recursive) @keyword
["==" "!=" "<" ">" "<=" ">=" "+" "-" "*" "/" "//" "%" "**" "~" "|" "="] @operator
["(" ")" "[" "]" "{" "}"] @punctuation.bracket
["," "." ":"] @punctuation.delimiter

(string) @string
[(integer) (float)] @number
[(boolean) (none)] @constant.builtin
(comment) @comment

(attribute_expression attribute: (identifier) @property)
(block_statement name: (identifier) @function)
(macro_statement name: (identifier) @function)
(call_expression function: (identifier) @function)
(call_expression function: (attribute_expression attribute: (identifier) @function.method))
(filter_item name: (identifier) @function)
(test_expression test: (identifier) @function)
(parameter name: (identifier) @variable.parameter)
(argument name: (identifier) @variable.parameter)
((identifier) @variable.builtin (#any-of? @variable.builtin "loop" "self" "caller" "varargs" "kwargs"))
