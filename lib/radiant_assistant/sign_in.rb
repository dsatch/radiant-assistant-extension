require "doorkeeper"

module RadiantAssistant
  # Connecting by signing in: the AI app sends the person here, they log in to
  # Radiant and approve it, and the app gets a pass that lasts an hour and that
  # it can renew. Doorkeeper does the OAuth part. A site has one Doorkeeper
  # set-up, so if it already has its own, signing in isn't offered here.
  module SignIn
    APPS = "assistant.apps".freeze
    USUAL_APPS = "claude.ai, chatgpt.com".freeze
    SCOPE = "look_up".freeze
    ENDPOINT = "/admin/assistant/mcp".freeze
    HOST = /\A(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}\z/

    # The address this request came to, such as https://example.org.
    class Current < ActiveSupport::CurrentAttributes
      attribute :site
    end

    class << self
      def ready? = !!@ready

      # After the site's own initializers, in case it uses Doorkeeper itself.
      def set_up
        return if @ready || Doorkeeper.configured?

        Doorkeeper.configure do
          orm :active_record
          application_class  "RadiantAssistant::SignIn::App"
          access_grant_class "RadiantAssistant::SignIn::Grant"
          access_token_class "RadiantAssistant::SignIn::Pass"
          # Radiant's, which asks people to log in and brings them back.
          base_controller "::ApplicationController"
          resource_owner_authenticator { current_user }

          grant_flows %w[authorization_code]
          client_authentication "none"
          force_pkce
          pkce_code_challenge_methods %w[S256]
          authorization_code_expires_in 5.minutes
          access_token_expires_in 1.hour
          use_refresh_token
          hash_token_secrets
          allow_token_introspection false
          default_scopes SCOPE

          # An app is known by the https address of a page its maker publishes
          # about it. Only addresses on the site's list are ever fetched.
          use_client_id_metadata_documents scopes: [SCOPE]
          allow_client_id_metadata_document { |address| SignIn.app_allowed?(address) }
          # For programs on the person's own computer, such as Claude Code.
          allow_http_loopback_redirect_uris true

          resource_indicator_validator ->(wanted, _app) { wanted == [SignIn.resource] }
          require_resource_indicator true
        end
        # A site can have several addresses, and Doorkeeper expects one.
        Doorkeeper.config.define_singleton_method(:issuer) { Current.site }
        @ready = true
      end

      def apps
        value = ::Radiant::Config[APPS]
        (value.nil? ? USUAL_APPS : value).split(/[\s,]+/).reject(&:empty?)
      end

      def app_allowed?(address)
        uri = URI.parse(address.to_s)
        uri.is_a?(URI::HTTPS) && uri.port == 443 && apps.include?(uri.host.to_s.downcase)
      rescue URI::InvalidURIError
        false
      end

      # What a pass is for: this site's assistant, and nothing else.
      def resource(site = Current.site) = "#{site}#{ENDPOINT}"
      def information_address(site) = "#{site}/.well-known/oauth-protected-resource#{ENDPOINT}"

      # Tells an app where to sign in. It holds only addresses.
      def information(env)
        request = ActionDispatch::Request.new(env)
        return [404, { "content-type" => "application/json" }, ["{}"]] unless RadiantAssistant.on? && ready?

        body = { resource: resource(request.base_url), authorization_servers: [request.base_url], scopes_supported: [SCOPE],
                 bearer_methods_supported: ["header"] }
        [200, { "content-type" => "application/json", "cache-control" => "no-store" }, [JSON.generate(body)]]
      end

      # The connection a pass belongs to, if the pass is good.
      def connection_for(token, site)
        return unless ready?

        pass = Pass.by_token(token)
        return unless pass&.acceptable?(SCOPE) && pass.resource == resource(site) && app_allowed?(pass.application&.uid)

        connection = Connection.find_by(user_id: pass.resource_owner_id, app_address: pass.application.uid) or return
        # The new pass has arrived, so the renewal that made it is finished with.
        pass.revoke_previous_refresh_token!
        connection
      end

      def forget(user_id, app_address)
        app = App.find_by(uid: app_address) or return
        [Grant, Pass].each { _1.where(resource_owner_id: user_id, application_id: app.id).delete_all }
      end

      # Clears away what can't be used again.
      def tidy
        Grant.where(created_at: ...1.day.ago).delete_all
        Pass.where(revoked_at: ...1.day.ago).or(Pass.where(refresh_token_revoked_at: ...1.day.ago))
            .or(Pass.where(created_at: ...Connection::UNUSED.ago)).delete_all
      end
    end
  end
end
