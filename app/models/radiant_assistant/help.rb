module RadiantAssistant
  # The written help on this site: this extension's own guide, each installed
  # extension's docs/manual.md (or its README.md), the guides extensions add,
  # and Radiant's help for each tag. Searched a section at a time.
  class Help
    Section = Data.define(:source, :heading, :text, :readme, :also) do
      def initialize(readme: false, also: "", **) = super
      def id = "#{source}: #{heading}"
    end

    GUIDE = "Radiant guide"
    # Other words people use for a section, under its heading in the file.
    ALSO = /^<!-- also: (.*?) -->\n?/
    COMMON_WORDS = %w[a about after all an and any are as at be been but by can could did do does else every for from get got had has have how if i in into is it its me my no not now of on one only or our out please same should so some something still than that the their them then there they this to use used want was were what when where which while who why will with would you your].to_set.freeze

    class << self
      def sections = manuals.flat_map { |title, path| read(title, path) } + tag_sections

      # The best sections for some words, best first: those with most of the
      # words, the rarer ones and those in a heading counting for more, and
      # long sections no better off for their length. A README is mostly for
      # developers, so a manual comes before it.
      def search(words, limit: 6)
        wanted = terms(words)
        all = sections.map { |section| [section, "#{section.id} #{section.also}".downcase, section.text.downcase] }
        return [] if wanted.empty? || all.empty?

        # From the start of a word, so that eat isn't found in created.
        starts = wanted.to_h { |term| [term, /(?<![[:alnum:]])#{Regexp.escape(term)}/] }
        rarity = starts.transform_values do |start|
          Math.log(1 + (all.size / (1.0 + all.count { |_, heading, text| heading.match?(start) || text.match?(start) })))
        end
        # A word that's nowhere in the help shouldn't count against a section.
        known = wanted.select { |term| all.any? { |_, heading, text| heading.match?(starts[term]) || text.match?(starts[term]) } }
        return [] if known.empty?

        usual = [all.sum { _3.length } / all.size, 1].max
        found = all.filter_map do |section, heading, text|
          here = known.select { |term| heading.match?(starts[term]) || text.match?(starts[term]) }
          next if here.size * 3 < known.size

          name = section.heading.downcase.delete_prefix("r:")
          score = here.sum do |term|
            count = text.scan(starts[term]).size
            rarity[term] * ((heading.match?(starts[term]) ? 2 : 0) + (name == term ? 3 : 0) + (count / (count + 0.5 + (text.length / usual.to_f))))
          end
          [score * (section.readme ? 0.6 : 1), section]
        end
        found.sort_by.with_index { |(score, _), index| [-score, index] }.first(limit).map(&:last)
      end

      # By its id, or by its heading alone.
      def find(id)
        wanted = id.to_s.strip
        sections.find { _1.id.casecmp?(wanted) } || sections.find { _1.heading.split(" > ").last.casecmp?(wanted) }
      end

      # What this extension's own guide covers.
      def guide_headings = sections.select { _1.source == GUIDE }.map { _1.heading.split(" > ").last }

      # Where the help is, by title. An extension without either file has none.
      def manuals
        own = Dir[Engine.root.join("guide/*.md")].sort.reject { File.basename(_1) == "briefing.md" }.map { [GUIDE, _1] }
        extensions = ::Radiant::Extension.extensions.filter_map do |extension|
          path = %w[docs/manual.md README.md].map { extension.root.join(_1) }.find(&:file?)
          [extension.extension_name, path.to_s] if path
        end
        own + extensions + RadiantAssistant.contributions.values.flat_map(&:manuals).map { [_1.title, _1.path] }
      end

      private

      def terms(words)
        words.to_s.downcase.gsub(/n['’]t\b|['’]\w+/, "").scan(/[[:alnum:]:_]+/).reject { COMMON_WORDS.include?(_1) || _1.length < 2 }
          .map { stem(_1) }.uniq.first(12)
      end

      # The start that a word's forms share, so that deleted finds deleting.
      def stem(word)
        return word if word.include?(":") || word.length < 4 || word == "news"
        return word.sub(/(?<=[^sui])s\z/, "") if word.length == 4

        word.sub(/(?<=...)(ing|ed|es|e|s)\z/, "").sub(/(?<=..)([bdgmnprt])\1\z/, '\1')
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
          also = text[ALSO, 1].to_s
          text = text.sub(ALSO, "").strip
          sections << Section.new(source: title, heading: trail.compact.join(" > ").presence || title, text: text, readme: readme, also: also) unless text.empty?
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
