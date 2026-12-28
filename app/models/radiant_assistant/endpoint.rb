module RadiantAssistant
  # Where AI programs connect: /admin/assistant/mcp. Every request brings a
  # connection's token.
  class Endpoint
    PER_MINUTE = 120

    def self.call(env) = new(env).call

    def initialize(env)
      @request = ActionDispatch::Request.new(env)
    end

    def call
      return refuse(404, "Not found") unless RadiantAssistant.on?
      return refuse(403, "Connect over https") unless @request.ssl? || @request.local?

      token = @request.get_header("HTTP_AUTHORIZATION").to_s[/\ABearer +(\S+)\z/i, 1]
      connection = Connection.for_token(token, @request.base_url)
      return refuse(401, "This connection isn't known, or has been removed", "www-authenticate" => challenge(token)) unless connection
      return refuse(405, "Use POST", "allow" => "POST") unless @request.post?
      return refuse(429, "Too many lookups. Try again in a minute", "retry-after" => "60") if too_many?(connection)

      connection.used!
      answer(connection)
    end

    private

    def answer(connection)
      zone = ::Radiant::Config["local.timezone"].presence
      I18n.with_locale(connection.user.locale.presence || I18n.default_locale) do
        Time.use_zone(zone || Time.zone_default) do
          status, headers, body = Server.new(connection).respond(Rack::Request.new(@request.env))
          [status, headers.merge("cache-control" => "no-store"), body]
        end
      end
    end

    def too_many?(connection) = Limit.over?(connection.id, PER_MINUTE)

    # Tells an app that can sign in where to start.
    def challenge(token)
      return "Bearer" unless SignIn.ready?

      parts = { error: ("invalid_token" if token), scope: SignIn::SCOPE, resource_metadata: SignIn.information_address(@request.base_url) }
      "Bearer #{parts.compact.map { |name, value| %(#{name}="#{value}") }.join(', ')}"
    end

    def refuse(status, message, headers = {})
      [status, { "content-type" => "application/json", "cache-control" => "no-store" }.merge(headers), [{ error: message }.to_json]]
    end
  end
end
