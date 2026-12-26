; The grammar knows only lists. What such a word at the beginning of one does is by custom.
((list_lit . (sym_lit) @keyword)
  (#any-of? @keyword "def" "defn" "defn-" "defmacro" "defmulti" "defmethod" "defonce" "defprotocol" "defrecord" "deftype" "defstruct" "deftest" "ns" "fn" "let" "letfn" "loop" "recur" "if" "if-not"
    "if-let" "if-some" "when" "when-not" "when-let" "when-some" "when-first" "cond" "condp" "cond->" "cond->>" "case" "do" "doseq" "dotimes" "doto" "for" "while" "try" "catch" "finally" "throw" "binding"
    "with-open" "with-local-vars" "with-redefs" "and" "or" "not" "import" "require" "use" "quote" "var" "extend-type" "extend-protocol" "reify" "proxy" "->" "->>" "some->" "some->>" "as->"))
((list_lit . (sym_lit) @_def . (meta_lit)* . (sym_lit) @function)
  (#any-of? @_def "def" "defn" "defn-" "defmacro" "defmulti" "defmethod" "defonce" "deftest" "defprotocol" "defrecord" "deftype"))
