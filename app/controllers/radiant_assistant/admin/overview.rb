module RadiantAssistant
  module Admin
    # What the assistant's page shows.
    module Overview
      private

      def overview
        everyone = current_user.admin?
        @connections = Connection.current.select { everyone || _1.user_id == current_user.id }
        uses = Use.recent.limit(50)
        @uses = everyone ? uses : uses.where(user_id: current_user.id)
      end
    end
  end
end
