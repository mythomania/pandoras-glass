; Beside highlights.scm, which is as its authors have it: what it leaves out or has wrong, or in names that others use, too.
((identifier) @constant (#match? @constant "^[A-Z][A-Z\\d_]+$"))
[(integer_literal) (float_literal)] @number
["=" "==" "!=" "<=" ">=" "&&" "||" "!" "+" "-" "/" "%" "->" "=>" ".." "..=" "?" "|" "^" "<<" ">>" "+=" "-=" "*=" "/="] @operator
(shorthand_field_identifier) @property
(attribute_item) @attribute
(outer_doc_comment_marker "/" @comment)
(inner_doc_comment_marker "!" @comment)
