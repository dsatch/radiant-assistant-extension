module RadiantAssistant
  module SignIn
    # Where an app swaps its code for a pass, and renews it.
    class TokensController < Doorkeeper::TokensController
      include ThisSite

      PER_MINUTE = 60

      before_action :not_too_often
      # So that nothing is renewed for a connection that has ended.
      before_action(only: :create) { Connection.clear_ended && SignIn.tidy }

      private

      def not_too_often
        head :too_many_requests if Limit.over?("passes/#{request.remote_ip}", PER_MINUTE)
      end
    end
  end
end
