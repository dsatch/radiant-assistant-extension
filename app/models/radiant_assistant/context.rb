module RadiantAssistant
  # What an ability is given besides its input: who is asking, through which
  # connection, and the pages they may see.
  class Context
    attr_reader :connection

    def initialize(connection)
      @connection = connection
    end

    def user = connection.user
    def role?(*roles) = roles.any? { |role| user.has_role?(role) }

    # For the record of a suggestion: whose assistant made it.
    def made_by = "#{user.name}'s assistant (#{connection.name})"

    def pages = (@pages ||= VisiblePages.new(everything: RadiantAssistant.read_private_pages?))

    # Ends the ability, telling the assistant why.
    def refuse(message) = raise(Refusal, message)
  end
end
