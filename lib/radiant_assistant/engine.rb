require "radiant/extension"

module RadiantAssistant
  # The assistant as a Radiant extension (Rails engine). It's off until an
  # administrator turns it on, under Settings.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Assistant"
    description    "Lets your own AI assistant look things up on this site and answer questions. It can't change anything."
    version        RadiantAssistant::VERSION
    url            "https://github.com/dsatch/radiant-assistant-extension"

    nav "Settings" do |tab|
      tab.add_item "Assistant", "/admin/assistant"
    end

    # Ahead of Radiant's last route, which takes every address.
    initializer "radiant_assistant.routes" do |app|
      app.routes.prepend do
        # For AI programs. Not a controller, so that what they send isn't
        # written to the site's log as a form's fields are.
        match "admin/assistant/mcp", to: ->(env) { RadiantAssistant::Endpoint.call(env) }, via: :all, as: :assistant_endpoint

        scope "admin", module: "radiant_assistant/admin", as: "admin" do
          resource :assistant, only: %i[show update]
          resources :assistant_connections, only: %i[create destroy], path: "assistant/connections", controller: "connections"
        end
      end
    end

    config.to_prepare do
      RadiantAssistant::Settings.register
      RadiantAssistant::Lookups.register
      ::User.include(RadiantAssistant::ConnectedUser) unless ::User < RadiantAssistant::ConnectedUser
    end
  end
end
