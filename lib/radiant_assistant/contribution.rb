module RadiantAssistant
  # What one extension adds to the assistant.
  class Contribution
    Manual = Data.define(:title, :path)

    attr_reader :extension, :abilities, :manuals, :settings, :parts, :page_limits

    def initialize(extension)
      @extension = extension
      @abilities, @manuals, @parts, @page_limits = [], [], [], []
      @settings = {}
    end

    # See Ability for the options.
    def lookup(name, **options, &action) = ability(name, :lookup, options, action)
    def suggestion(name, **options, &action) = ability(name, :suggestion, options, action)

    # A guide in Markdown to search, besides the extension's docs/manual.md
    # or README.md, which are found by themselves.
    def manual(title, path) = @manuals << Manual.new(title, path.to_s)

    # Settings whose values an assistant may see, on behalf of administrators
    # or of the roles given ([] for everybody). The value of any other setting
    # is never shown.
    def safe_settings(*keys, roles: [:admin]) = keys.flatten.each { |key| @settings[key.to_s] = roles }

    # Page parts that hold something the site itself keeps private, such as
    # who a form is emailed to.
    def private_parts(*names) = @parts.concat(names.flatten.map { _1.to_s.downcase })

    # Pages to treat as private, with all the pages below them. The block is
    # given every page, and returns the ids.
    def private_pages(&block) = @page_limits << block

    private

    def ability(name, kind, options, action)
      raise ArgumentError, "#{extension} adds #{name} twice" if @abilities.any? { _1.name == name.to_s }

      @abilities << Ability.new(name: name, kind: kind, extension: extension, **options, &action)
    end
  end
end
