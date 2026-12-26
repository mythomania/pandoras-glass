; Beside highlights.scm, which is as its authors have it: what it leaves out or has wrong, or in names that others use, too.
["goto" "#elifdef" "#elifndef"] @keyword
["/" "%" "/=" "*=" "%=" "&=" "|=" "^=" "<<=" ">>=" "<<" ">>" "<=" ">=" "!" "~" "|" "^" "?"] @operator
["(" ")" "[" "]" "{" "}"] @punctuation.bracket
["," ":" "..."] @punctuation.delimiter
[(true) (false)] @constant.builtin
(escape_sequence) @escape
(char_literal) @string
(type_qualifier) @keyword
(storage_class_specifier) @keyword
(preproc_def name: (identifier) @constant)
(preproc_function_def name: (identifier) @function)
(preproc_ifdef name: (identifier) @constant)
(attribute_specifier (_) @attribute)
