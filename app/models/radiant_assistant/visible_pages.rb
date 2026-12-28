module RadiantAssistant
  # The pages an assistant may see. Unless an administrator has opened up
  # unpublished and private pages, those are the ones anybody can see on the
  # site: published, and neither they nor a page above them limited.
  class VisiblePages
    include Enumerable

    def initialize(everything: false)
      @everything = everything
      @all = ::Page.order(:position, :id).to_a
      @by_id = @all.index_by(&:id)
      layouts = ::Layout.all.index_by(&:id)
      # Fills in what page.path and page.layout look for, so that they don't
      # each ask the database.
      @all.each do |page|
        page.association(:parent).target = @by_id[page.parent_id]
        page.association(:layout).target = layouts[page.layout_id]
      end
      @below = @all.group_by(&:parent_id)
      @limited = limited_ids
      @visible = @all.select { |page| everything || public?(page) }
    end

    def everything? = @everything
    def each(&) = @visible.each(&)
    def include?(page) = visible_ids.include?(page.id)
    def children(page) = @below.fetch(page.id, []).select { include?(_1) }
    def limited?(page) = @limited.include?(page.id)

    # The top page, or where that can't be seen, the highest pages that can.
    def tops = @visible.reject { |page| page.parent && include?(page.parent) }

    # A page by its address, such as /about/, or its id; nil when there isn't
    # one or it can't be seen, without saying which.
    def find_page(wanted)
      wanted = wanted.to_s.strip
      return @visible.find { _1.id == wanted.to_i } if wanted.match?(/\A\d+\z/)

      address = clean(wanted.sub(%r{\Ahttps?://[^/]*}i, "").sub(/[?#].*\z/m, ""))
      @visible.find { clean(_1.path) == address }
    end

    private

    def clean(address) = "/#{address}/".gsub(%r{/+}, "/").downcase
    def visible_ids = (@visible_ids ||= @visible.to_set(&:id))

    def public?(page)
      page.published? && (page.published_at.nil? || page.published_at <= Time.current) && !limited?(page)
    end

    # The limited pages, with every page below them.
    def limited_ids
      waiting = RadiantAssistant.contributions.values.flat_map(&:page_limits).flat_map { |ids| Array(ids.call(@all)) }
      waiting.each_with_object(Set.new) do |id, found|
        waiting.concat(@below.fetch(id, []).map(&:id)) if found.add?(id)
      end
    end
  end
end
