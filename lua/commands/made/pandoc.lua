-- Made by lua/commands/from_manuals/write_lua.lua from pandoc.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPandoc = { is = "pandoc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPandoc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPandoc)
		return { is = "pandoc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPandoc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pandoc", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPandoc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ words.checked_text(value) }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--from=" .. words.checked_text(value) }, {  })
	end
	function command.read(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--read=" .. words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--to=" .. words.checked_text(value) }, {  })
	end
	function command.write(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--write=" .. words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.data_dir(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--data-dir=" .. value.path }, { value })
	end
	function command.defaults(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--defaults=" .. value.path }, { value })
	end
	function command.bash_completion()
		--: returns(OfPandoc)
		return made({ "--bash-completion" }, {})
	end
	function command.verbose()
		--: returns(OfPandoc)
		return made({ "--verbose" }, {})
	end
	function command.quiet()
		--: returns(OfPandoc)
		return made({ "--quiet" }, {})
	end
	function command.fail_if_warnings(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--fail-if-warnings=" .. value }, {  }) end return made({ "--fail-if-warnings" }, {})
	end
	function command.log(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--log=" .. value.path }, { value })
	end
	function command.list_input_formats()
		--: returns(OfPandoc)
		return made({ "--list-input-formats" }, {})
	end
	function command.list_output_formats()
		--: returns(OfPandoc)
		return made({ "--list-output-formats" }, {})
	end
	function command.list_extensions(value)
		--: is(value, Optional(String))
		--: returns(OfPandoc)
		if value then return made({ "--list-extensions=" .. words.checked_text(value) }, {  }) end return made({ "--list-extensions" }, {})
	end
	function command.list_highlight_languages()
		--: returns(OfPandoc)
		return made({ "--list-highlight-languages" }, {})
	end
	function command.list_highlight_styles()
		--: returns(OfPandoc)
		return made({ "--list-highlight-styles" }, {})
	end
	function command.version()
		--: returns(OfPandoc)
		return made({ "--version" }, {})
	end
	function command.help()
		--: returns(OfPandoc)
		return made({ "--help" }, {})
	end
	function command.shift_heading_level_by(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--shift-heading-level-by=" .. words.text_from_number(value) }, {  })
	end
	function command.base_header_level(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--base-header-level=" .. words.text_from_number(value) }, {  })
	end
	function command.indented_code_classes(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--indented-code-classes=" .. words.checked_text(value) }, {  })
	end
	function command.default_image_extension(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--default-image-extension=" .. words.checked_text(value) }, {  })
	end
	function command.file_scope(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--file-scope=" .. value }, {  }) end return made({ "--file-scope" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.lua_filter(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--lua-filter=" .. words.checked_text(value) }, {  })
	end
	function command.metadata(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--metadata=" .. words.checked_text(value) }, {  })
	end
	function command.metadata_file(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--metadata-file=" .. value.path }, { value })
	end
	function command.preserve_tabs(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--preserve-tabs=" .. value }, {  }) end return made({ "--preserve-tabs" }, {})
	end
	function command.tab_stop(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--tab-stop=" .. words.text_from_number(value) }, {  })
	end
	function command.track_changes(value)
		--: is(value, OneOf("accept", "reject", "all"))
		--: returns(OfPandoc)
		return made({ "--track-changes=" .. value }, {  })
	end
	function command.extract_media(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--extract-media=" .. value.path }, { value })
	end
	function command.abbreviations(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--abbreviations=" .. value.path }, { value })
	end
	function command.trace(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--trace=" .. value }, {  }) end return made({ "--trace" }, {})
	end
	function command.standalone()
		--: returns(OfPandoc)
		return made({ "--standalone" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--template=" .. words.checked_text(value) }, {  })
	end
	function command.variable(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--variable=" .. words.checked_text(value) }, {  })
	end
	function command.variable_json(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--variable-json=" .. words.checked_text(value) }, {  })
	end
	function command.sandbox(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--sandbox=" .. value }, {  }) end return made({ "--sandbox" }, {})
	end
	function command.print_default_template(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--print-default-template=" .. words.checked_text(value) }, {  })
	end
	function command.print_default_data_file(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--print-default-data-file=" .. value.path }, { value })
	end
	function command.eol(value)
		--: is(value, OneOf("crlf", "lf", "native"))
		--: returns(OfPandoc)
		return made({ "--eol=" .. value }, {  })
	end
	function command.dpi(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--dpi=" .. words.text_from_number(value) }, {  })
	end
	function command.wrap(value)
		--: is(value, OneOf("auto", "none", "preserve"))
		--: returns(OfPandoc)
		return made({ "--wrap=" .. value }, {  })
	end
	function command.columns(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--columns=" .. words.text_from_number(value) }, {  })
	end
	function command.toc(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--toc=" .. value }, {  }) end return made({ "--toc" }, {})
	end
	function command.table_of_contents(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--table-of-contents=" .. value }, {  }) end return made({ "--table-of-contents" }, {})
	end
	function command.toc_depth(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--toc-depth=" .. words.text_from_number(value) }, {  })
	end
	function command.lof(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--lof=" .. value }, {  }) end return made({ "--lof" }, {})
	end
	function command.list_of_figures(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--list-of-figures=" .. value }, {  }) end return made({ "--list-of-figures" }, {})
	end
	function command.lot(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--lot=" .. value }, {  }) end return made({ "--lot" }, {})
	end
	function command.list_of_tables(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--list-of-tables=" .. value }, {  }) end return made({ "--list-of-tables" }, {})
	end
	function command.strip_comments(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--strip-comments=" .. value }, {  }) end return made({ "--strip-comments" }, {})
	end
	function command.no_highlight()
		--: returns(OfPandoc)
		return made({ "--no-highlight" }, {})
	end
	function command.highlight_style(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--highlight-style=" .. words.checked_text(value) }, {  })
	end
	function command.print_highlight_style(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--print-highlight-style=" .. words.checked_text(value) }, {  })
	end
	function command.syntax_definition(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--syntax-definition=" .. value.path }, { value })
	end
	function command.include_in_header(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--include-in-header=" .. words.checked_text(value) }, {  })
	end
	function command.include_before_body(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--include-before-body=" .. words.checked_text(value) }, {  })
	end
	function command.include_after_body(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--include-after-body=" .. words.checked_text(value) }, {  })
	end
	function command.resource_path(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--resource-path=" .. words.checked_text(value) }, {  })
	end
	function command.request_header(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--request-header=" .. words.checked_text(value) }, {  })
	end
	function command.no_check_certificate(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--no-check-certificate=" .. value }, {  }) end return made({ "--no-check-certificate" }, {})
	end
	function command.self_contained(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--self-contained=" .. value }, {  }) end return made({ "--self-contained" }, {})
	end
	function command.embed_resources(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--embed-resources=" .. value }, {  }) end return made({ "--embed-resources" }, {})
	end
	function command.link_images(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--link-images=" .. value }, {  }) end return made({ "--link-images" }, {})
	end
	function command.html_q_tags(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--html-q-tags=" .. value }, {  }) end return made({ "--html-q-tags" }, {})
	end
	function command.ascii(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--ascii=" .. value }, {  }) end return made({ "--ascii" }, {})
	end
	function command.reference_links(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--reference-links=" .. value }, {  }) end return made({ "--reference-links" }, {})
	end
	function command.reference_location(value)
		--: is(value, OneOf("block", "section", "document"))
		--: returns(OfPandoc)
		return made({ "--reference-location=" .. value }, {  })
	end
	function command.figure_caption_position(value)
		--: is(value, OneOf("above", "below"))
		--: returns(OfPandoc)
		return made({ "--figure-caption-position=" .. value }, {  })
	end
	function command.table_caption_position(value)
		--: is(value, OneOf("above", "below"))
		--: returns(OfPandoc)
		return made({ "--table-caption-position=" .. value }, {  })
	end
	function command.markdown_headings(value)
		--: is(value, OneOf("setext", "atx"))
		--: returns(OfPandoc)
		return made({ "--markdown-headings=" .. value }, {  })
	end
	function command.list_tables(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--list-tables=" .. value }, {  }) end return made({ "--list-tables" }, {})
	end
	function command.top_level_division(value)
		--: is(value, OneOf("default", "section", "chapter", "part"))
		--: returns(OfPandoc)
		return made({ "--top-level-division=" .. value }, {  })
	end
	function command.number_sections(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--number-sections=" .. value }, {  }) end return made({ "--number-sections" }, {})
	end
	function command.number_offset(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--number-offset=" .. words.checked_text(value) }, {  })
	end
	function command.listings(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--listings=" .. value }, {  }) end return made({ "--listings" }, {})
	end
	function command.incremental(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--incremental=" .. value }, {  }) end return made({ "--incremental" }, {})
	end
	function command.slide_level(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--slide-level=" .. words.text_from_number(value) }, {  })
	end
	function command.section_divs(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--section-divs=" .. value }, {  }) end return made({ "--section-divs" }, {})
	end
	function command.email_obfuscation(value)
		--: is(value, OneOf("none", "javascript", "references"))
		--: returns(OfPandoc)
		return made({ "--email-obfuscation=" .. value }, {  })
	end
	function command.id_prefix(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--id-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.title_prefix(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--title-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.css(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--css=" .. words.checked_text(value) }, {  })
	end
	function command.reference_doc(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--reference-doc=" .. words.checked_text(value) }, {  })
	end
	function command.split_level(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--split-level=" .. words.text_from_number(value) }, {  })
	end
	function command.chunk_template(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--chunk-template=" .. words.checked_text(value) }, {  })
	end
	function command.epub_chapter_level(value)
		--: is(value, Number)
		--: returns(OfPandoc)
		return made({ "--epub-chapter-level=" .. words.text_from_number(value) }, {  })
	end
	function command.epub_cover_image(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--epub-cover-image=" .. value.path }, { value })
	end
	function command.epub_title_page(value)
		--: is(value, OneOf("true", "false"))
		--: returns(OfPandoc)
		return made({ "--epub-title-page=" .. value }, {  })
	end
	function command.epub_metadata(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--epub-metadata=" .. value.path }, { value })
	end
	function command.epub_embed_font(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--epub-embed-font=" .. value.path }, { value })
	end
	function command.epub_subdirectory(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--epub-subdirectory=" .. value.path }, { value })
	end
	function command.ipynb_output(value)
		--: is(value, OneOf("all", "none", "best"))
		--: returns(OfPandoc)
		return made({ "--ipynb-output=" .. value }, {  })
	end
	function command.pdf_engine(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--pdf-engine=" .. words.checked_text(value) }, {  })
	end
	function command.pdf_engine_opt(value)
		--: is(value, String)
		--: returns(OfPandoc)
		return made({ "--pdf-engine-opt=" .. words.checked_text(value) }, {  })
	end
	function command.citeproc()
		--: returns(OfPandoc)
		return made({ "--citeproc" }, {})
	end
	function command.bibliography(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--bibliography=" .. value.path }, { value })
	end
	function command.csl(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--csl=" .. value.path }, { value })
	end
	function command.citation_abbreviations(value)
		--: is(value, Place)
		--: returns(OfPandoc)
		return made({ "--citation-abbreviations=" .. value.path }, { value })
	end
	function command.natbib()
		--: returns(OfPandoc)
		return made({ "--natbib" }, {})
	end
	function command.biblatex()
		--: returns(OfPandoc)
		return made({ "--biblatex" }, {})
	end
	function command.mathjax(value)
		--: is(value, Optional(String))
		--: returns(OfPandoc)
		if value then return made({ "--mathjax=" .. words.checked_text(value) }, {  }) end return made({ "--mathjax" }, {})
	end
	function command.mathml()
		--: returns(OfPandoc)
		return made({ "--mathml" }, {})
	end
	function command.webtex(value)
		--: is(value, Optional(String))
		--: returns(OfPandoc)
		if value then return made({ "--webtex=" .. words.checked_text(value) }, {  }) end return made({ "--webtex" }, {})
	end
	function command.katex(value)
		--: is(value, Optional(String))
		--: returns(OfPandoc)
		if value then return made({ "--katex=" .. words.checked_text(value) }, {  }) end return made({ "--katex" }, {})
	end
	function command.gladtex()
		--: returns(OfPandoc)
		return made({ "--gladtex" }, {})
	end
	function command.dump_args(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--dump-args=" .. value }, {  }) end return made({ "--dump-args" }, {})
	end
	function command.ignore_args(value)
		--: is(value, Optional(OneOf("true", "false")))
		--: returns(OfPandoc)
		if value then return made({ "--ignore-args=" .. value }, {  }) end return made({ "--ignore-args" }, {})
	end
	function command.shift_heading_level_by_()
		--: returns(OfPandoc)
		return made({ "--shift-heading-level-by" }, {})
	end
	M.itself = command
end

return M
