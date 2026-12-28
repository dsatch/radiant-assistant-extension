module RadiantAssistant
  module SignIn
    # Before anything else: none of this exists while the assistant is off, and
    # it's only over https, except on the computer the site runs on.
    module ThisSite
      extend ActiveSupport::Concern

      included { prepend_before_action :this_site }

      private

      def this_site
        return head(:not_found) unless RadiantAssistant.on? && SignIn.ready?
        return head(:forbidden) unless request.ssl? || request.local?

        Current.site = request.base_url
      end
    end
  end
end
