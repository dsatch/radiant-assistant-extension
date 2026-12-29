require "mcp"
require "radiant_assistant/version"
require "radiant_assistant/ability"
require "radiant_assistant/contribution"
require "radiant_assistant/sign_in"
require "radiant_assistant/engine"

# Lets an AI assistant look things up on a Radiant site. What it can do comes
# from extensions, this one included, each adding its part by name:
#
#   config.to_prepare do
#     if defined?(RadiantAssistant)
#       RadiantAssistant.add("Forum") do |assistant|
#         assistant.lookup "forum_categories", title: "Forum categories",
#                          description: "Lists the forum's categories." do |input, context|
#           ...
#         end
#         assistant.safe_settings "forum.name"
#       end
#     end
#   end
#
# See Contribution for everything an extension can add.
module RadiantAssistant
  # Said to the assistant instead of an answer.
  class Refusal < StandardError; end

  ON = "assistant.on?"
  READ_PRIVATE_PAGES = "assistant.read_private_pages?"
  SUGGEST = "assistant.suggest?"

  class << self
    # Adds an extension's part, in place of what it added before: Rails runs
    # to_prepare again when code is reloaded.
    def add(extension)
      part = Contribution.new(extension)
      yield part
      others = contributions.except(extension).values.flat_map(&:abilities).map(&:name)
      taken = part.abilities.map(&:name) & others
      raise ArgumentError, "another extension already has the ability #{taken.join(', ')}" if taken.any?

      contributions[extension] = part
    end

    def contributions = (@contributions ||= {})
    def abilities = contributions.values.flat_map(&:abilities)

    # What a connection may use, for the person whose it is.
    def abilities_for(connection)
      abilities.select { |ability| ability.for?(connection.user) && (!ability.suggesting? || (suggestions? && connection.can_suggest?)) }
    end

    # Whether an extension has added any, and whether an administrator allows
    # them. Each person then allows it for their own connection.
    def suggestions_possible? = abilities.any?(&:suggestion?)
    def suggestions? = suggestions_possible? && !!::Radiant::Config[SUGGEST]

    def on? = !!::Radiant::Config[ON]
    def read_private_pages? = !!::Radiant::Config[READ_PRIVATE_PAGES]
  end
end
