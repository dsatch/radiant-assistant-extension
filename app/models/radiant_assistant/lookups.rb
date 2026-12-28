module RadiantAssistant
  # The assistant's own abilities, added the way any extension adds its own.
  # All of them only read.
  module Lookups
    MOST_PAGES = 200
    MOST_FOUND = 40
    LONGEST_TEXT = 20_000
    TEXT = { type: "string" }.freeze

    module_function

    def register
      RadiantAssistant.add("Assistant") do |assistant|
        assistant.lookup("describe_site", title: "Site summary",
          description: "What this site runs: Radiant's version, the extensions installed, page types, text filters, the " \
                       "sections of the Radiant guide, and what the person you're helping may do. Look here first.") { |_, context| describe_site(context) }

        assistant.lookup("search_help", title: "Search the help",
          description: "Searches the guides and manuals for Radiant and this site's extensions, and the help for every tag. Give a few " \
                       "plain words. Or give a section, by its id from an earlier search or its name in the site summary, to read all of it.",
          input: { words: TEXT, section: TEXT.merge(description: "A section's id or name, to read it in full") }) { |input, context| search_help(input, context) }

        assistant.lookup("tag_help", title: "Tag help",
          description: "The help for one Radius tag, such as children:each, or without a name, the list of this site's tags. Some tags " \
                       "belong to one page type: give it to see those too.",
          input: { tag: TEXT, page_type: TEXT }, records: ->(input) { input[:tag] }) { |input, context| tag_help(input, context) }

        assistant.lookup("check_tags", title: "Check some tags",
          description: "Checks Radius tags without running them: that each exists on this site, and is closed properly. Always check tags " \
                       "you've written before giving them to anybody. It can't tell whether they do what was wanted.",
          input: { text: TEXT, page_type: TEXT }, required: [:text]) { |input, context| check_tags(input, context) }

        assistant.lookup("list_pages", title: "Page tree",
          description: "Pages in the order of the site's page tree, with their addresses, statuses, page types and layouts. Give a page's " \
                       "address or id to list what's below it, and how many levels to go down (1 to 10, usually 2).",
          input: { below: TEXT, levels: { type: "integer", minimum: 1, maximum: 10 } },
          records: ->(input) { input[:below] }) { |input, context| list_pages(input, context) }

        assistant.lookup("read_page", title: "Read a page",
          description: "One page, by its address or id: its details, fields, and parts as they're written, with their tags. A long part is " \
                       "cut: ask for it by name, from the character it stopped at, to read on.",
          input: { page: TEXT, part: TEXT, from: { type: "integer", minimum: 0 } }, required: [:page],
          records: ->(input) { input[:page] }) { |input, context| read_page(input, context) }

        assistant.lookup("search_pages", title: "Search pages",
          description: "Pages containing all of some words, or using a tag (such as children:each), a layout, a snippet or a page type. " \
                       "A page has to match everything given.",
          input: { words: TEXT, tag: TEXT, layout: TEXT, snippet: TEXT, page_type: TEXT },
          records: ->(input) { input.except(:words).map { |name, value| "#{name} #{value}" }.join(", ") }) { |input, context| search_pages(input, context) }

        assistant.lookup("read_layout", title: "Read a layout or snippet", roles: %i[designer admin],
          description: "What a layout or a snippet contains, by name. Without a name, lists them.",
          input: { layout: TEXT, snippet: TEXT, from: { type: "integer", minimum: 0 } },
          records: ->(input) { input[:layout] || input[:snippet] }) { |input, context| read_layout(input, context) }

        assistant.lookup("settings_help", title: "Settings help",
          description: "What the site's settings do. Give a setting's key, or words to search for. A setting's value is given only where " \
                       "it's safe to.",
          input: { key: TEXT, words: TEXT }, records: ->(input) { input[:key] }) { |input, context| settings_help(input, context) }

        # Everybody with an admin login can see these on the General page.
        assistant.safe_settings "admin.title", "site.title", "site.host", "local.timezone", "defaults.locale",
          "defaults.page.filter", "defaults.page.parts", "defaults.page.fields", "defaults.page.status",
          "defaults.page.child_order", "defaults.snippet.filter", "user.allow_password_reset?", roles: []
        # Who a form is emailed to is in these, for the mailer extension.
        assistant.private_parts "mailer", "config"
        assistant.private_pages { |pages| limited_to_groups + pages.reject { on_site?(_1) }.map(&:id) }
      end
    end

    # With the reader extension: pages limited to groups of readers. A record
    # with any page type counts, however it was stored.
    def limited_to_groups
      return [] unless defined?(::RadiantReader::Permission)

      ::RadiantReader::Permission.where(permitted_type: ["Page", *::Page.descendants.map(&:name)].uniq).distinct.pluck(:permitted_id)
    end

    # With the scheduler extension: pages that haven't appeared, or have expired.
    def on_site?(page) = !page.respond_to?(:on_site?) || page.on_site?

    def describe_site(context)
      types = [::Page, *::Page.descendants].reject(&:missing?).uniq.sort_by(&:display_name)
      {
        site: ::Radiant::Config["site.title"].presence || ::Radiant::Config["admin.title"],
        radiant: "Radiant for Rails #{Rails::VERSION::MAJOR} (its version number says #{::Radiant::Version})",
        extensions: ::Radiant::Extension.extensions.sort_by { _1.extension_name.downcase }.map do |extension|
          { name: extension.extension_name, about: extension.description,
            version: (extension.version if context.role?(:admin)) }.compact
        end,
        page_types: types.map { |type| { name: type.display_name, about: type.description.to_s.squish.truncate(200).presence }.compact },
        text_filters: ::TextFilter.descendants_names,
        guide_sections: Help.guide_headings,
        pages: context.pages.count,
        unpublished_and_private_pages: context.pages.everything? ? "included" : "left out",
        you_are_helping: { may_edit_layouts: context.role?(:designer, :admin), administrator: context.role?(:admin) }
      }
    end

    def search_help(input, context)
      if input[:section].present?
        section = Help.find(input[:section]) or context.refuse("There's no section called that. Search for it with words.")
        return { id: section.id, text: section.text.first(LONGEST_TEXT) }
      end
      context.refuse("Give some words to search for.") if input[:words].blank?

      found = Help.search(input[:words])
      return "The help has nothing on that. Say so rather than guess, or try other words." if found.empty?

      { sections: found.map { |section| { id: section.id, text: section.text.truncate(2500, omission: "… (ask for this section's id to read the rest)") } } }
    end

    def tag_help(input, context)
      type = page_type(input[:page_type], context)
      help = TagHelp.descriptions(type)
      name = input[:tag].to_s.strip.delete_prefix("<").delete_prefix("r:")[/\A[-\w:]+/]
      return { tags: type.tags.uniq.to_h { |tag| [tag, TagHelp.brief(help[tag].to_s)] } } unless name

      unless type.tags.include?(name)
        near = type.tags.select { |tag| tag.include?(name) || (tag.split(":") & name.split(":")).any? }.first(15)
        owners = ::Page.descendants.reject(&:missing?).select { _1.tags.include?(name) }.map(&:display_name)
        context.refuse(["There's no r:#{name} tag #{'on this site' if owners.empty?}#{"on that page type, but there is on: #{owners.join(', ')}" if owners.any?}.",
                        ("Similar: #{near.join(', ')}." if near.any?)].compact.join(" "))
      end
      { tag: name, help: help[name].presence || "This tag has no help written.", out_of_date: TagHelp.deprecated(name),
        inside_it: type.tags.select { _1.start_with?("#{name}:") }.uniq.first(60).presence }.compact
    end

    def check_tags(input, context)
      problems = TagCheck.problems(input[:text], page_type: page_type(input[:page_type], context))
      return "No mistakes found: every tag exists here and is closed properly. This doesn't check what the tags do." if problems.empty?

      { problems: problems.map(&:to_h) }
    end

    def list_pages(input, context)
      pages = context.pages
      if input[:below].present?
        top = pages.find_page(input[:below]) or no_page(input[:below], context)
        start = pages.children(top)
      else
        start = pages.tops
      end
      listed, cut = [], false
      walk = lambda do |level_pages, level|
        level_pages.each do |page|
          break cut = true if listed.size >= MOST_PAGES

          children = pages.children(page)
          listed << PageText.summary(page, pages).merge(pages_below: children.size)
          walk.call(children, level + 1) if level < (input[:levels] || 2)
        end
      end
      walk.call(start, 1)
      { pages: listed, note: [("Only the first #{MOST_PAGES}: list below one page to see more." if cut), left_out(pages)].compact.join(" ").presence }.compact
    end

    def read_page(input, context)
      pages = context.pages
      page = pages.find_page(input[:page]) or no_page(input[:page], context)
      parts = page.parts.to_a
      if input[:part].present?
        parts = parts.select { _1.name.casecmp?(input[:part].to_s) }
        context.refuse("That page has no part called #{input[:part]}. It has: #{page.parts.map(&:name).join(', ')}.") if parts.empty?
      end
      PageText.summary(page, pages).merge(
        breadcrumb: page.breadcrumb, published: page.published_at&.to_date&.iso8601, last_changed: page.updated_at&.iso8601,
        fields: page.fields.to_h { [_1.name, _1.content] },
        parts: parts.map { |part| part_text(part, input[:part].present? ? input[:from].to_i : 0) },
        version: PageText.version(page)
      ).compact
    end

    def part_text(part, from)
      return { name: part.name, private: "Not shown to assistants: this part can hold private details, such as email addresses." } if PageText.private_part?(part.name)

      { name: part.name, filter: part.filter_id.presence }.compact.merge(cut(part.content, from))
    end

    # Text from a character on, and where to read on from if there's more.
    def cut(text, from)
      text = text.to_s
      ending = from + LONGEST_TEXT
      { text: text[from, LONGEST_TEXT].to_s, read_on_from: (ending if ending < text.length), length: (text.length if ending < text.length) }.compact
    end

    def search_pages(input, context)
      pages = context.pages
      search = PageSearch.new(pages, **input.slice(:words, :tag, :layout, :snippet, :page_type))
      context.refuse("Say what to search for: words, a tag, a layout, a snippet or a page type.") if search.empty?

      found = search.results
      { found: found.size,
        pages: found.first(MOST_FOUND).map { |result| PageText.summary(result.page, pages).merge({ where: result.where.presence }.compact) },
        note: [("Only the first #{MOST_FOUND} are listed." if found.size > MOST_FOUND), left_out(pages)].compact.join(" ").presence }.compact
    end

    def read_layout(input, context)
      snippets = defined?(::Snippet) ? ::Snippet : nil
      if input[:layout].blank? && input[:snippet].blank?
        return { layouts: ::Layout.pluck(:name), snippets: snippets&.pluck(:name) }.compact
      end

      kind, wanted = input[:layout].present? ? [::Layout, input[:layout]] : [snippets, input[:snippet]]
      record = kind&.find_by(name: wanted) or
        context.refuse("There's no #{input[:layout].present? ? 'layout' : 'snippet'} called #{wanted}. Ask without a name for the list.")
      { name: record.name, content_type: record.try(:content_type).presence, filter: record.try(:filter_id).presence }.compact
        .merge(cut(record.content, input[:from].to_i))
    end

    def settings_help(input, context)
      help = SettingsHelp.new(context.user)
      if input[:key].present?
        found = help.find(input[:key].to_s.strip) or context.refuse("There's no help for a setting called #{input[:key]}. Search for it with words.")
        return found.to_h
      end
      found = help.search(input[:words])
      return "No setting matches that." if found.empty?
      return { settings: found.map(&:key), note: "Ask for one by its key, or give words to search for." } if input[:words].blank?

      { settings: found.first(MOST_FOUND).map(&:to_h) }
    end

    # Found by name among the types there are, never made from what was sent.
    def page_type(name, context)
      return ::Page if name.blank?

      [::Page, *::Page.descendants].reject(&:missing?).find { |type| [type.name, type.display_name].any? { _1.to_s.casecmp?(name.to_s.strip) } } or
        context.refuse("There's no page type called #{name}. The site summary lists them.")
    end

    def no_page(wanted, context)
      context.refuse("There's no page at #{wanted} that you may see. #{left_out(context.pages)}".strip)
    end

    def left_out(pages) = ("Unpublished pages, and private ones, aren't shown to assistants on this site." unless pages.everything?)
  end
end
