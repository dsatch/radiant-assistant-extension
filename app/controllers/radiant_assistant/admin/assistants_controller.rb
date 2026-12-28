module RadiantAssistant
  module Admin
    # Settings, Assistant: everybody with an admin login sees their own
    # connections. Administrators see everybody's, and the settings.
    class AssistantsController < ::ApplicationController
      require_role :admin, only: [:update], denied_url: { controller: "/admin/pages", action: "index" },
                   denied_message: "You must have administrative privileges to perform this action."

      include Overview

      def show = overview

      def update
        wrong = Settings.save(params.fetch(:settings, {}).permit(*Settings::NOTES.keys, SignIn::APPS).to_h)
        if wrong.any?
          return redirect_to admin_assistant_path, status: :see_other, flash: { error: t("radiant_assistant.bad_apps", apps: wrong.join(", ")) }
        end

        redirect_to admin_assistant_path, notice: t("radiant_assistant.saved"), status: :see_other
      end
    end
  end
end
