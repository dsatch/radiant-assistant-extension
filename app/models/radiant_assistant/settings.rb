module RadiantAssistant
  # The assistant's two settings, both off to begin with.
  module Settings
    NOTES = {
      ON => "Lets people with an admin login connect their own AI assistant to the site",
      READ_PRIVATE_PAGES => "Lets assistants read unpublished pages, and pages limited to groups of readers"
    }.freeze

    module_function

    def register(definitions = ::Radiant::Config.definitions)
      NOTES.each do |key, notes|
        next if definitions[key] && !definitions[key].empty?

        definitions[key] = ::Radiant::Config::Definition.new(type: :boolean, notes: notes, definer: "radiant_assistant")
      end
    end

    def save(values)
      NOTES.each_key { |key| ::Radiant::Config[key] = values[key] == "1" ? "true" : "false" if values.key?(key) }
    end
  end
end
