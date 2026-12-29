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

      # Whether it may suggest changes. Only the person whose it is can allow
      # that, as suggestions are made in their name.
      def update
        connection = find_connection
        allow = params[:can_suggest] == "1"
        return head(:forbidden) if allow && !(connection.user_id == current_user.id && RadiantAssistant.suggestions?)

        connection.update_columns(can_suggest: allow)
        redirect_to admin_assistant_path, status: :see_other,
                    notice: t("radiant_assistant.#{allow ? 'may_suggest' : 'may_not_suggest'}", name: connection.name)
      end

      def destroy
        connection = find_connection
        connection.destroy
        redirect_to admin_assistant_path, notice: t("radiant_assistant.removed", name: connection.name), status: :see_other
      end

      private

      def find_connection = (current_user.admin? ? Connection.all : Connection.where(user_id: current_user.id)).find(params[:id])
    end
  end
end
