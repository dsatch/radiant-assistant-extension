module RadiantAssistant
  module SignIn
    # Asks the person whether to let the app in. Always asks: an app that was
    # approved before isn't let in without them.
    class AuthorizationsController < Doorkeeper::AuthorizationsController
      include ThisSite

      PER_MINUTE = 20

      layout "application" # Radiant's

      skip_before_action :set_standard_body_style
      before_action :not_too_often
      after_action :only_as_itself

      private

      def not_too_often
        head :too_many_requests if Limit.over?("approve/#{current_user.id}", PER_MINUTE)
      end

      # Not inside another website's page, where somebody could be led to
      # press Allow without seeing what it is.
      def only_as_itself
        response.headers["Content-Security-Policy"] = "frame-ancestors 'none'"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Cache-Control"] = "no-store"
        # Not "no-referrer": browsers then hide where the form was sent from
        # even from this site, and Rails turns it away.
        response.headers["Referrer-Policy"] = "same-origin"
      end

      # First, as clearing an ended connection takes its codes and passes.
      def before_successful_authorization(context = nil)
        Connection.clear_ended
        super
      end

      def after_successful_authorization(context)
        Connection.signed_in(user: current_user, app: pre_auth.client.application,
                             can_suggest: RadiantAssistant.suggestions? && params[:can_suggest] == "1")
        super
      end
    end
  end
end
