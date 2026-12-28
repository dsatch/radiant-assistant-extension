module RadiantAssistant
  module SignIn
    # What an app shows with each lookup, and the means to renew it. Only
    # digests of both are kept.
    class Pass < ActiveRecord::Base
      include ::Doorkeeper::Orm::ActiveRecord::Mixins::AccessToken
      self.table_name = "radiant_assistant_passes"
    end
  end
end
