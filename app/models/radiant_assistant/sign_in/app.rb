module RadiantAssistant
  module SignIn
    # An AI app somebody has asked to connect, as its maker describes it.
    class App < ActiveRecord::Base
      include ::Doorkeeper::Orm::ActiveRecord::Mixins::Application
      self.table_name = "radiant_assistant_apps"

      # Doorkeeper puts the maker's site first: "claude.ai: Claude".
      def self.title(app) = app.name.split(": ", 2).last.first(60)
    end
  end
end
