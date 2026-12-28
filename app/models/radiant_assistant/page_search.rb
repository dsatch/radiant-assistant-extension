module RadiantAssistant
  # Pages containing some words, or using a tag, layout, snippet or page type.
  # A page has to match everything asked for.
  class PageSearch
    Found = Data.define(:page, :where)

    def initialize(pages, words: nil, tag: nil, layout: nil, snippet: nil, page_type: nil)
      @pages, @words = pages, words.to_s.downcase.split.uniq.first(8)
      @tag = tag.to_s.strip.delete_prefix("<").delete_prefix("r:")[/\A[-\w:]+/]
      @layout, @snippet, @page_type = [layout, snippet, page_type].map { _1.to_s.strip.presence }
    end

    def empty? = @words.empty? && [@tag, @layout, @snippet, @page_type].none?

    def results
      candidates = @pages.select { layout?(_1) && page_type?(_1) }
      return candidates.map { Found.new(page: _1, where: []) } if @words.empty? && !@tag && !@snippet

      ids = candidates.map(&:id)
      parts, fields = texts(::PagePart, ids), texts(::PageField, ids)
      candidates.filter_map do |page|
        written = parts.fetch(page.id, []).reject { |name, _| PageText.private_part?(name) }
        where = matches(page, written, fields.fetch(page.id, []))
        Found.new(page: page, where: where) if where
      end
    end

    private

    def texts(records, ids)
      ids.each_slice(500).flat_map { records.where(page_id: _1).order(:id).pluck(:page_id, :name, :content) }
        .group_by(&:first).transform_values { |rows| rows.map { |_, name, content| [name, content.to_s] } }
    end

    def layout?(page) = @layout.nil? || page.layout&.name.to_s.casecmp?(@layout)
    def page_type?(page) = @page_type.nil? || [page.class.display_name, page.class.name].any? { _1.to_s.casecmp?(@page_type) }

    # Where it was found, or nil if something wasn't.
    def matches(page, parts, fields)
      where = []
      { tag_pattern => @tag, snippet_pattern => @snippet }.each do |pattern, wanted|
        next unless wanted

        using = parts.filter_map { |name, text| excerpt("part #{name}", text, pattern) }
        return if using.empty?

        where.concat(using)
      end
      places = [["title", "#{page.title} #{page.breadcrumb} #{page.slug}"]] + parts.map { |name, text| ["part #{name}", text] } +
               fields.map { |name, text| ["field #{name}", text] }
      @words.each do |word|
        place = places.find { |_, text| text.downcase.include?(word) } or return
        where << excerpt(*place, /#{Regexp.escape(word)}/i)
      end
      where.compact.uniq.first(5)
    end

    def tag_pattern = %r{<r:#{Regexp.escape(@tag.to_s)}(?=[\s/>])}
    def snippet_pattern = /<r:snippet\s[^>]*name\s*=\s*["']#{Regexp.escape(@snippet.to_s)}["']/i

    def excerpt(place, text, pattern)
      found = text.match(pattern) or return
      from = [found.begin(0) - 60, 0].max
      { in: place, text: text[from, 180].gsub(/\s+/, " ").strip }
    end
  end
end
