module RadiantAssistant
  # One thing an assistant can do. A lookup only reads: the database refuses
  # any change while it runs. A suggestion leaves something for a person to
  # decide on, and is only for connections allowed to suggest. So is a lookup
  # that's about suggestions, such as how they're going. There's no third kind: nothing here approves, publishes or deletes.
  class Ability
    KINDS = %i[lookup suggestion].freeze

    attr_reader :name, :kind, :title, :description, :roles, :input, :required, :extension

    # - name: lowercase letters, digits and underscores
    # - roles: any one of these lets a user use it, such as [:designer, :admin].
    #   Empty: everybody with an admin login
    # - input: JSON Schema properties, such as { page: { type: "string" } }
    # - suggesting: a lookup that's only for connections allowed to suggest
    # - records: what the usage record says was looked up, from the input. It
    #   must not be somebody's own words
    # - action: called with the input, a hash, and a Context
    def initialize(name:, kind:, title:, description:, extension:, roles: [], input: {}, required: [], records: nil, suggesting: false, &action)
      raise ArgumentError, "#{name} must be a lookup or a suggestion" unless KINDS.include?(kind)
      raise ArgumentError, "#{name.inspect} isn't a name for an ability" unless name.to_s.match?(/\A[a-z][a-z0-9_]*\z/)
      raise ArgumentError, "#{name} needs a block" unless action

      @name, @kind, @title, @description, @extension = name.to_s, kind, title, description, extension
      @roles, @input, @required, @records, @action = Array(roles), input, required.map(&:to_s), records, action
      @suggesting = suggesting || suggestion?
    end

    def lookup? = kind == :lookup
    def suggestion? = kind == :suggestion
    def suggesting? = @suggesting
    def for?(user) = roles.empty? || roles.any? { |role| user.has_role?(role) }
    def subject(input) = @records&.call(input).to_s.first(200).presence

    def call(input, context)
      return @action.call(input, context) unless lookup?

      ActiveRecord::Base.while_preventing_writes { @action.call(input, context) }
    end
  end
end
