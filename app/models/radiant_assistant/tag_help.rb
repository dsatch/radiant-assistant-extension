module RadiantAssistant
  # The tags on this site and their help, as under Available Tags in the page
  # editor.
  module TagHelp
    module_function

    def descriptions(page_type)
      page_type.tag_descriptions.sort.to_h { |name, text| [name, ::Radiant::Taggable::Util.strip_leading_whitespace(text.to_s).strip] }
    end

    # Its first words, for a list.
    def brief(text) = text.gsub(/\s+/, " ").truncate(110, separator: " ")

    def deprecated(name)
      options = ::Radiant::Taggable.tag_deprecations[name] or return
      "This tag is out of date." + (options[:substitute] ? " Use r:#{options[:substitute]} instead." : "")
    end
  end
end
