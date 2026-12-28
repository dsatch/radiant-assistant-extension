module RadiantAssistant
  # What the site's settings are for. A setting's value is only ever given
  # when an extension has listed it as safe, and only to the roles it's safe
  # for.
  class SettingsHelp
    Setting = Data.define(:key, :label, :notes, :value, :shown) do
      def to_h = { key: key, label: label, about: notes, value: (shown ? value : "not shown to assistants") }.compact
    end

    def initialize(user)
      @user = user
      @safe = RadiantAssistant.contributions.values.map(&:settings).reduce({}, :merge)
    end

    def find(key) = keys.include?(key) ? setting(key) : nil

    def search(words)
      terms = words.to_s.downcase.split
      keys.map { setting(_1) }.select { |found| terms.all? { "#{found.key} #{found.label} #{found.notes}".downcase.include?(_1) } }
    end

    # The settings somebody has described. One that's only in the database
    # isn't mentioned at all.
    def keys = @keys ||= (::Radiant::Config.definitions.reject { |_, definition| definition.empty? }.keys + @safe.keys).uniq.sort

    private

    def setting(key)
      label = I18n.t("config.#{key}", default: "")
      Setting.new(key: key, label: (label.presence if label.is_a?(String)), notes: notes(key), shown: shown?(key),
                  value: (::Radiant::Config[key] if shown?(key)))
    end

    def notes(key) = ::Radiant::Config.definitions[key]&.notes.then { _1 if _1.is_a?(String) }

    def shown?(key)
      roles = @safe[key]
      !!roles && (roles.empty? || roles.any? { @user.has_role?(_1) })
    end
  end
end
