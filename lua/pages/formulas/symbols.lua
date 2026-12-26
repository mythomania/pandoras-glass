-- The commands of TeX, and of AMS's packages, that stand for a single sign, as KaTeX and pandoc know them, by what class of atom they are (The TeXbook, chapter 17).
--
--   symbols[name] -> { class, text }; name: without "\\"
--: Symbol = { class = String, text = String }

-- letter: a letter of the formula, slanted; upright: one that stands upright.
local LISTS = {
	letter = "alpha α beta β gamma γ delta δ epsilon ϵ varepsilon ε zeta ζ eta η theta θ vartheta ϑ iota ι kappa κ varkappa ϰ lambda λ mu μ nu ν xi ξ omicron ο pi π varpi ϖ rho ρ varrho ϱ sigma σ varsigma ς " ..
		"tau τ upsilon υ phi ϕ varphi φ chi χ psi ψ omega ω digamma ϝ imath ı jmath ȷ partial ∂ varGamma Γ varDelta Δ varTheta Θ varLambda Λ varXi Ξ varPi Π varSigma Σ varUpsilon Υ varPhi Φ varPsi Ψ varOmega Ω",
	upright = "Gamma Γ Delta Δ Theta Θ Lambda Λ Xi Ξ Pi Π Sigma Σ Upsilon Υ Phi Φ Psi Ψ Omega Ω nabla ∇ hbar ℏ hslash ℏ ell ℓ wp ℘ Re ℜ Im ℑ aleph ℵ beth ℶ gimel ℷ daleth ℸ eth ð mho ℧ Finv Ⅎ Game ⅁ " ..
		"infty ∞ emptyset ∅ varnothing ∅ forall ∀ exists ∃ nexists ∄ neg ¬ lnot ¬ top ⊤ bot ⊥ angle ∠ measuredangle ∡ sphericalangle ∢ triangle △ triangledown ▽ square □ Box □ Diamond ◊ lozenge ◊ blacklozenge ⧫ " ..
		"blacksquare ■ bigstar ★ clubsuit ♣ diamondsuit ♢ heartsuit ♡ spadesuit ♠ flat ♭ natural ♮ sharp ♯ surd √ prime ′ backprime ‵ degree ° dag † ddag ‡ S § P ¶ copyright © pounds £ yen ¥ euro € checkmark ✓ " ..
		"maltese ✠ diagup ╱ diagdown ╲ blacktriangle ▲ blacktriangledown ▼ complement ∁ vdots ⋮ AA Å aa å ae æ AE Æ oe œ OE Œ o ø O Ø ss ß % % # # $ $ _ _ & & Vert ‖ vert | | ‖ backslash \\ lq ‘ rq ’ infin ∞ R ℝ N ℕ Z ℤ " ..
		"Q ℚ C ℂ natnums ℕ reals ℝ cnums ℂ alef ℵ",
	inner = "ldots … cdots ⋯ dotsc … dotsb ⋯ dotsm ⋯ dotsi ⋯ dotso … ddots ⋱ mathellipsis …",
	bin = "pm ± mp ∓ times × div ÷ cdot ⋅ ast ∗ star ⋆ circ ∘ bullet ∙ cap ∩ cup ∪ uplus ⊎ sqcap ⊓ sqcup ⊔ vee ∨ lor ∨ wedge ∧ land ∧ setminus ∖ smallsetminus ∖ wr ≀ diamond ⋄ bigtriangleup △ bigtriangledown ▽ " ..
		"triangleleft ◃ triangleright ▹ lhd ⊲ rhd ⊳ unlhd ⊴ unrhd ⊵ oplus ⊕ ominus ⊖ otimes ⊗ oslash ⊘ odot ⊙ bigcirc ◯ dagger † ddagger ‡ amalg ⨿ dotplus ∔ Cap ⋒ Cup ⋓ doublecap ⋒ doublecup ⋓ barwedge ⊼ veebar ⊻ " ..
		"doublebarwedge ⩞ boxminus ⊟ boxtimes ⊠ boxdot ⊡ boxplus ⊞ divideontimes ⋇ ltimes ⋉ rtimes ⋊ leftthreetimes ⋋ rightthreetimes ⋌ curlywedge ⋏ curlyvee ⋎ circleddash ⊝ circledast ⊛ circledcirc ⊚ centerdot ⋅ " ..
		"intercal ⊺ gtrdot ⋗ lessdot ⋖ bmod mod",
	rel = "leq ≤ le ≤ geq ≥ ge ≥ neq ≠ ne ≠ equiv ≡ sim ∼ simeq ≃ approx ≈ cong ≅ propto ∝ varpropto ∝ prec ≺ succ ≻ preceq ⪯ succeq ⪰ ll ≪ gg ≫ lll ⋘ ggg ⋙ llless ⋘ gggtr ⋙ asymp ≍ doteq ≐ models ⊨ perp ⟂ mid ∣ " ..
		"nmid ∤ parallel ∥ nparallel ∦ bowtie ⋈ Join ⋈ smile ⌣ frown ⌢ vdash ⊢ dashv ⊣ in ∈ notin ∉ ni ∋ owns ∋ subset ⊂ supset ⊃ subseteq ⊆ supseteq ⊇ nsubseteq ⊈ nsupseteq ⊉ subsetneq ⊊ supsetneq ⊋ " ..
		"varsubsetneq ⊊ varsupsetneq ⊋ subseteqq ⫅ supseteqq ⫆ subsetneqq ⫋ supsetneqq ⫌ Subset ⋐ Supset ⋑ sqsubset ⊏ sqsupset ⊐ sqsubseteq ⊑ sqsupseteq ⊒ leqq ≦ geqq ≧ leqslant ⩽ geqslant ⩾ lesssim ≲ gtrsim ≳ " ..
		"lessapprox ⪅ gtrapprox ⪆ lessgtr ≶ gtrless ≷ lesseqgtr ⋚ gtreqless ⋛ lesseqqgtr ⪋ gtreqqless ⪌ eqslantless ⪕ eqslantgtr ⪖ nless ≮ ngtr ≯ nleq ≰ ngeq ≱ lneq ⪇ gneq ⪈ lneqq ≨ gneqq ≩ lnsim ⋦ gnsim ⋧ " ..
		"lnapprox ⪉ gnapprox ⪊ nprec ⊀ nsucc ⊁ npreceq ⋠ nsucceq ⋡ precsim ≾ succsim ≿ precapprox ⪷ succapprox ⪸ preccurlyeq ≼ succcurlyeq ≽ curlyeqprec ⋞ curlyeqsucc ⋟ precnsim ⋨ succnsim ⋩ precneqq ⪵ succneqq ⪶ " ..
		"precnapprox ⪹ succnapprox ⪺ nsim ≁ ncong ≆ approxeq ≊ backsim ∽ backsimeq ⋍ thicksim ∼ thickapprox ≈ bumpeq ≏ Bumpeq ≎ doteqdot ≑ Doteq ≑ risingdotseq ≓ fallingdotseq ≒ circeq ≗ eqcirc ≖ eqsim ≂ triangleq ≜ " ..
		"between ≬ pitchfork ⋔ therefore ∴ because ∵ vDash ⊨ Vdash ⊩ Vvdash ⊪ nvdash ⊬ nvDash ⊭ nVdash ⊮ nVDash ⊯ vartriangleleft ⊲ vartriangleright ⊳ trianglelefteq ⊴ trianglerighteq ⊵ ntriangleleft ⋪ ntriangleright ⋫ " ..
		"ntrianglelefteq ⋬ ntrianglerighteq ⋭ blacktriangleleft ◀ blacktriangleright ▶ vartriangle △ shortmid ∣ shortparallel ∥ nshortmid ∤ nshortparallel ∦ backepsilon ∍ coloneqq ≔ eqqcolon ≕ Coloneqq ⩴ ratio ∶ " ..
		"vcentcolon ∶ dblcolon ∷ gets ← to → leftarrow ← rightarrow → leftrightarrow ↔ Leftarrow ⇐ Rightarrow ⇒ Leftrightarrow ⇔ longleftarrow ⟵ longrightarrow ⟶ longleftrightarrow ⟷ Longleftarrow ⟸ Longrightarrow ⟹ " ..
		"Longleftrightarrow ⟺ iff ⟺ implies ⟹ impliedby ⟸ mapsto ↦ longmapsto ⟼ hookleftarrow ↩ hookrightarrow ↪ leftharpoonup ↼ leftharpoondown ↽ rightharpoonup ⇀ rightharpoondown ⇁ rightleftharpoons ⇌ " ..
		"leftrightharpoons ⇋ leadsto ⇝ rightsquigarrow ⇝ leftrightsquigarrow ↭ uparrow ↑ downarrow ↓ updownarrow ↕ Uparrow ⇑ Downarrow ⇓ Updownarrow ⇕ nearrow ↗ searrow ↘ swarrow ↙ nwarrow ↖ nleftarrow ↚ nrightarrow ↛ " ..
		"nleftrightarrow ↮ nLeftarrow ⇍ nRightarrow ⇏ nLeftrightarrow ⇎ leftleftarrows ⇇ rightrightarrows ⇉ upuparrows ⇈ downdownarrows ⇊ leftrightarrows ⇆ rightleftarrows ⇄ Lleftarrow ⇚ Rrightarrow ⇛ " ..
		"twoheadleftarrow ↞ twoheadrightarrow ↠ leftarrowtail ↢ rightarrowtail ↣ looparrowleft ↫ looparrowright ↬ curvearrowleft ↶ curvearrowright ↷ circlearrowleft ↺ circlearrowright ↻ Lsh ↰ Rsh ↱ multimap ⊸ " ..
		"upharpoonleft ↿ upharpoonright ↾ downharpoonleft ⇃ downharpoonright ⇂ restriction ↾ dashleftarrow ⇠ dashrightarrow ⇢",
	open = "{ { lbrace { lbrack [ langle ⟨ lfloor ⌊ lceil ⌈ lgroup ⟮ lmoustache ⎰ lvert | lVert ‖ ulcorner ⌜ llcorner ⌞ llbracket ⟦",
	close = "} } rbrace } rbrack ] rangle ⟩ rfloor ⌋ rceil ⌉ rgroup ⟯ rmoustache ⎱ rvert | rVert ‖ urcorner ⌝ lrcorner ⌟ rrbracket ⟧",
	punct = "colon :",
	-- With what is above and below them above and below when the formula stands alone.
	op = "sum ∑ prod ∏ coprod ∐ bigcap ⋂ bigcup ⋃ bigvee ⋁ bigwedge ⋀ bigoplus ⨁ bigotimes ⨂ bigodot ⨀ biguplus ⨄ bigsqcup ⨆ bigsqcap ⨅",
	integral = "int ∫ iint ∬ iiint ∭ iiiint ⨌ oint ∮ oiint ∯ oiiint ∰ intop ∫ smallint ∫",
	["function"] = "sin sin cos cos tan tan cot cot sec sec csc csc sinh sinh cosh cosh tanh tanh coth coth arcsin arcsin arccos arccos arctan arctan arg arg deg deg dim dim exp exp hom hom ker ker lg lg ln ln log log " ..
		"sh sh ch ch th th tg tg ctg ctg cotg cotg cosec cosec arctg arctg arcctg arcctg",
	limit = "lim lim limsup lim_sup liminf lim_inf max max min min sup sup inf inf det det gcd gcd Pr Pr injlim inj_lim projlim proj_lim argmax arg_max argmin arg_min",
}
--: is(LISTS, Map(String, String))

local M = {}
--: is(M, Map(String, Symbol))

for class, list in pairs(LISTS) do
	for name, text in list:gmatch("(%S+) (%S+)") do
		local shown = text
		-- A thin space.
		if class == "limit" then shown = text:gsub("_", "\226\128\137") end
		M[name] = { class = class, text = shown }
	end
end

return M
