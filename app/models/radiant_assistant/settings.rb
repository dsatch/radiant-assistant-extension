module RadiantAssistant
  # The assistant's settings. The first three are off to begin with.
  module Settings
    NOTES = {
      ON => "Lets people with an admin login connect their own AI assistant to the site",
      READ_PRIVATE_PAGES => "Lets assistants read unpublished pages, and pages limited to groups of readers",
      SUGGEST => "Lets assistants suggest changes, for a person to approve"
    }.freeze

    module_function

    def register(definitions = ::Radiant::Config.definitions)
      NOTES.each do |key, notes|
        next if definitions[key] && !definitions[key].empty?

        definitions[key] = ::Radiant::Config::Definition.new(type: :boolean, notes: notes, definer: "radiant_assistant")
      end
      return if definitions[SignIn::APPS] && !definitions[SignIn::APPS].empty?

      definitions[SignIn::APPS] = ::Radiant::Config::Definition.new(notes: "Which companies' AI apps may connect by signing in", definer: "radiant_assistant")
    end

    # Returns the addresses that can't be right, and then saves nothing.
    def save(values)
      if values.key?(SignIn::APPS)
        apps = values[SignIn::APPS].to_s.downcase.split(/[\s,]+/).map { _1.sub(%r{\Ahttps?://}, "").delete_suffix("/") }.reject(&:empty?).uniq
        wrong = apps.grep_v(SignIn::HOST)
        return wrong if wrong.any?

        ::Radiant::Config[SignIn::APPS] = apps.join(", ")
      end
      NOTES.each_key { |key| ::Radiant::Config[key] = values[key] == "1" ? "true" : "false" if values.key?(key) }
      []
    end
  end
end
