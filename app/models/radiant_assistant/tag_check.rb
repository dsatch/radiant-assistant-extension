module RadiantAssistant
  # Finds mistakes in Radius tags without running them: tags this site doesn't
  # have, tags not closed or closed in the wrong order, and tags that aren't
  # written as tags. Needs only the text and, for tags that belong to a type
  # of page, that type.
  class TagCheck
    Problem = Data.define(:line, :tag, :message)
    LONGEST = 100_000

    def self.problems(text, page_type: ::Page) = new(text, page_type).problems

    def initialize(text, page_type = ::Page)
      @text = text.to_s
      @tags = Names.new(page_type.tags)
    end

    def problems
      return [Problem.new(line: 1, tag: nil, message: "This is too long to check: at most #{LONGEST} characters.")] if @text.length > LONGEST

      @problems, @open, @line = [], [], 1
      # The parser Radiant itself uses, so what counts as a tag is the same.
      parser = Radius::Parser.new(Radius::Context.new, tag_prefix: "r")
      pieces = parser.scanner.operate("r", @text)
      position = 0
      pieces.each do |piece|
        if piece.is_a?(Hash)
          tag(piece)
        else
          found = piece.empty? ? position : (@text.index(piece, position) || position)
          loose(piece, line_at(found))
          position = found + piece.length
          @line = line_at(position)
        end
      end
      @open.each { |name, line| add(line, name, "<r:#{name}> is never closed. Add </r:#{name}>, or write <r:#{name} /> if it has nothing inside.") }
      @problems.sort_by.with_index { |problem, index| [problem.line, index] }
    end

    private

    def line_at(position) = @text[0, position].count("\n") + 1
    def add(line, tag, message) = @problems << Problem.new(line: line, tag: tag, message: message)

    def tag(piece)
      name = piece[:name]
      return close(name) if piece[:flavor] == :close

      inside = @open.map(&:first)
      add(@line, name, "There's no <r:#{name}> tag here.") unless @tags.known?(name, inside: inside)
      snippet(piece[:attrs]["name"]) if name == "snippet"
      @open << [name, @line] if piece[:flavor] == :open
    end

    def close(name)
      return @open.pop if @open.last&.first == name

      if @open.none? { _1.first == name }
        add(@line, name, "</r:#{name}> closes a tag that isn't open.")
      else
        until @open.last.first == name
          left, line = @open.pop
          add(line, left, "<r:#{left}> has to be closed before </r:#{name}> on line #{@line}.")
        end
        @open.pop
      end
    end

    # What the parser took for ordinary text, but begins like a tag.
    def loose(text, line)
      text.scan(%r{</?r:[-\w:]*}) do |start|
        before = Regexp.last_match.pre_match
        add(line + before.count("\n"), start[/[-\w:]+\z/]&.delete_prefix("r:"),
            "#{start} isn't a finished tag. Check its quotation marks and the closing >.")
      end
    end

    def snippet(name)
      return if name.blank? || !defined?(::Snippet) || ::Snippet.exists?(name: name)

      add(@line, "snippet", "There's no snippet called #{name}.")
    end

    # Whether a tag would be found, by Radius's own rules: inside
    # <r:children>, <r:each> means children:each.
    class Names < Radius::Context
      Open = Struct.new(:name)

      def initialize(names)
        super()
        self.definitions = names.to_h { [_1, true] }
      end

      def known?(name, inside:)
        path = inside.flat_map { _1.split(":") }
        name.split(":").all? do |part|
          @tag_binding_stack = (path << part).map { Open.new(_1) }[0..-2]
          definitions.key?(qualified_tag_name(part))
        end
      end
    end
  end
end
