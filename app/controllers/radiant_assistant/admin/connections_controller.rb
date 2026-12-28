module RadiantAssistant
  module Admin
    class ConnectionsController < ::ApplicationController
      include Overview

      # Radiant darkens the page of a form it saves. This is still the same page.
      skip_before_action :set_standard_body_style

      # Shows the token on the page itself: it's never kept, so it can't be
      # shown after a redirect, or again.
      def create
        return redirect_to(admin_assistant_path, status: :see_other) unless RadiantAssistant.on?

        connection = Connection.start(user: current_user, name: params[:name], can_suggest: RadiantAssistant.suggestions? && params[:can_suggest] == "1")
        connection.persisted? ? @made = connection : flash.now[:error] = connection.errors.full_messages.to_sentence
        response.headers["Cache-Control"] = "no-store"
        overview
        render "radiant_assistant/admin/assistants/show", status: @made ? :created : :unprocessable_entity
      end

      def destroy
        connections = current_user.admin? ? Connection.all : Connection.where(user_id: current_user.id)
        connection = connections.find(params[:id])
        connection.destroy
        redirect_to admin_assistant_path, notice: t("radiant_assistant.removed", name: connection.name), status: :see_other
      end
    end
  end
end
