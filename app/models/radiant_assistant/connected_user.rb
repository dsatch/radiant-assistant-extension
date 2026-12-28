module RadiantAssistant
  # In ::User: removing a login removes its connections.
  module ConnectedUser
    extend ActiveSupport::Concern

    included do
      has_many :assistant_connections, class_name: "RadiantAssistant::Connection", dependent: :destroy
    end
  end
end
