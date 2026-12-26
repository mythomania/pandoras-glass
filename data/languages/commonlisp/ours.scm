; The grammar knows only lists here. What such a word at the beginning of one does is by custom.
((list_lit . (sym_lit) @keyword)
  (#any-of? @keyword "defparameter" "defvar" "defconstant" "defclass" "defstruct" "deftype" "defpackage" "in-package" "define-condition" "define-symbol-macro" "defsetf" "let" "let*" "flet" "labels"
    "macrolet" "if" "when" "unless" "cond" "case" "ecase" "typecase" "etypecase" "progn" "prog1" "block" "return" "return-from" "setf" "setq" "dolist" "dotimes" "do" "do*" "and" "or" "not" "declare"
    "declaim" "multiple-value-bind" "destructuring-bind" "handler-case" "handler-bind" "unwind-protect" "with-slots" "with-accessors" "eval-when" "function" "quote"))
((list_lit . (sym_lit) @_def . (sym_lit) @function)
  (#any-of? @_def "defparameter" "defvar" "defconstant" "defclass" "defstruct" "deftype" "define-condition"))
