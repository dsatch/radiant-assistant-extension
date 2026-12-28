module RadiantAssistant
  # A record of what an assistant looked up, kept for 30 days. It says which
  # page, tag or setting, never the words somebody searched for.
  class Use < ActiveRecord::Base
    self.table_name = "radiant_assistant_uses"
    KEPT = 30.days

    belongs_to :user, class_name: "::User", optional: true

    scope :recent, -> { where(created_at: KEPT.ago..).order(created_at: :desc, id: :desc) }

    def self.record(connection, ability, input)
      where(created_at: ...KEPT.ago).delete_all
      create!(connection_id: connection.id, user_id: connection.user_id, ability: ability.name, subject: ability.subject(input),
              connection_name: Context.new(connection).made_by.first(200))
    end

    # What the ability is called now, or its name if it's gone.
    def title = RadiantAssistant.abilities.find { _1.name == ability }&.title || ability
  end
end
