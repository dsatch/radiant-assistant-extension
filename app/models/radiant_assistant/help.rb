module RadiantAssistant
  # The written help on this site: this extension's own guide, each installed
  # extension's docs/manual.md (or its README.md), the guides extensions add,
  # and Radiant's help for each tag. Searched a section at a time.
  class Help
    Section = Data.define(:source, :heading, :text, :readme) do
      def initialize(readme: false, **) = super
      def id = "#{source}: #{heading}"
    end

    COMMON_WORDS = %w[a an and are be can do does for from get how i in is it me my of on only or something that the they this to what when where which why with you].to_set.freeze

    class << self
      def sections = manuals.flat_map { |title, path| read(title, path) } + tag_sections

      # The best sections for some words, best first: those with most of the
      # words, the rarer ones and those in a heading counting for more, and
      # long sections no better off for their length. A README is mostly for
      # developers, so a manual comes before it.
      def search(words, limit: 6)
        wanted = terms(words)
        all = sections.map { |section| [section, section.id.downcase, section.text.downcase] }
        return [] if wanted.empty? || all.empty?

        # From the start of a word, so that eat isn't found in created.
        starts = wanted.to_h { |term| [term, /(?<![[:alnum:]])#{Regexp.escape(term)}/] }
        rarity = starts.transform_values do |start|
          Math.log(1 + (all.size / (1.0 + all.count { |_, heading, text| heading.match?(start) || text.match?(start) })))
        end
        usual = [all.sum { _3.length } / all.size, 1].max
        found = all.filter_map do |section, heading, text|
          here = wanted.select { |term| heading.match?(starts[term]) || text.match?(starts[term]) }
          next if here.size * 2 < wanted.size

          name = section.heading.downcase.delete_prefix("r:")
          score = here.sum do |term|
            count = text.scan(starts[term]).size
            rarity[term] * ((heading.match?(starts[term]) ? 2 : 0) + (name == term ? 3 : 0) + (count / (count + 0.5 + (text.length / usual.to_f))))
          end
          [score * (section.readme ? 0.6 : 1), section]
        end
        found.sort_by.with_index { |(score, _), index| [-score, index] }.first(limit).map(&:last)
      end

      def find(id) = sections.find { _1.id.casecmp?(id.to_s.strip) }

      # Where the help is, by title. An extension without either file has none.
      def manuals
        own = Dir[Engine.root.join("guide/*.md")].sort.reject { File.basename(_1) == "briefing.md" }.map { ["Radiant guide", _1] }
        extensions = ::Radiant::Extension.extensions.filter_map do |extension|
          path = %w[docs/manual.md README.md].map { extension.root.join(_1) }.find(&:file?)
          [extension.extension_name, path.to_s] if path
        end
        own + extensions + RadiantAssistant.contributions.values.flat_map(&:manuals).map { [_1.title, _1.path] }
      end

      private

      def terms(words)
        words.to_s.downcase.gsub(/n['’]t\b|['’]\w+/, "").scan(/[[:alnum:]:_]+/).reject { COMMON_WORDS.include?(_1) || _1.length < 2 }
          .map { _1.include?(":") || _1.length < 5 ? _1 : _1.sub(/(?<=...)(ing|ed|s)\z/, "") }.uniq.first(12)
      end

      def tag_sections
        TagHelp.descriptions(::Page).map { |name, text| Section.new(source: "Tag help", heading: "r:#{name}", text: text) }
      end

      # A file's sections, read again when it changes.
      def read(title, path)
        @read ||= Concurrent::Map.new
        changed = File.mtime(path)
        kept = @read[[title, path]]
        return kept.last if kept&.first == changed

        split(title, File.read(path, encoding: "UTF-8").scrub, readme: File.basename(path).casecmp?("README.md")).tap { @read[[title, path]] = [changed, _1] }
      rescue Errno::ENOENT
        []
      end

      def split(title, markdown, readme: false)
        trail, lines, sections, code = [], [], [], false
        finish = lambda do
          text = lines.join.strip
          sections << Section.new(source: title, heading: trail.compact.join(" > ").presence || title, text: text, readme: readme) unless text.empty?
          lines = []
        end
        markdown.each_line do |line|
          code = !code if line.start_with?("```", "~~~")
          if !code && (heading = line.match(/\A(\#{1,4})\s+(.+?)\s*#*\s*\z/))
            finish.call
            trail = trail.first(heading[1].length - 1)
            trail[heading[1].length - 1] = heading[2]
          else
            lines << line
          end
        end
        finish.call
        sections
      end
    end
  end
end
