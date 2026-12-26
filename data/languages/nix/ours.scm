; Beside highlights.scm, which is as its authors have it: what it leaves out or has wrong, or in names that others use, too.
; The first pattern counts in this language.
((identifier) @constant.builtin (#any-of? @constant.builtin "true" "false" "null"))
(interpolation "${" @punctuation.special "}" @punctuation.special)
