module RadiantAssistant
  module SignIn
    # The code an app is given on approval and swaps for a pass, once.
    class Grant < ActiveRecord::Base
      include ::Doorkeeper::Orm::ActiveRecord::Mixins::AccessGrant
      self.table_name = "radiant_assistant_grants"
    end
  end
end
