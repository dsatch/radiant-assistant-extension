module RadiantAssistant
  # A page as an assistant is told about it: its parts and fields as they were
  # written, tags and all, not as the site shows them.
  module PageText
    module_function

    def summary(page, pages)
      { id: page.id, title: page.title, address: page.path, status: page.status&.name,
        page_type: page.class.display_name, layout: layout(page), limited: (true if pages.limited?(page)) }.compact
    end

    def layout(page)
      own = page.association(:layout).target
      return own.name if own

      page.layout&.then { "#{_1.name} (from the page above)" }
    end

    def private_part?(name) = RadiantAssistant.contributions.values.any? { _1.parts.include?(name.to_s.downcase) }

    # Changes whenever what's written on the page does. A suggestion carries
    # the version it was made from, so a page changed since is noticed.
    def version(page)
      written = [page.title, page.slug, page.breadcrumb, page.class_name, page.layout_id, page.status_id, page.parent_id,
                 page.parts.sort_by(&:id).map { [_1.name, _1.filter_id, _1.content] },
                 page.fields.sort_by(&:id).map { [_1.name, _1.content] }]
      Digest::SHA256.hexdigest(written.to_json).first(16)
    end
  end
end
