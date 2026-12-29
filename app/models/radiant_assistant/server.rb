module RadiantAssistant
  # The abilities of one connection, in the protocol AI programs speak (the
  # Model Context Protocol), made anew for each request.
  class Server
    MOST_BYTES = 1_000_000

    def initialize(connection)
      @connection = connection
    end

    # A Rack response to a request.
    def respond(rack_request)
      # Each request brings the connection's token, which a web page in
      # somebody's browser doesn't have, so where it comes from isn't checked
      # as well. Nothing is kept between requests.
      ::MCP::Server::Transports::StreamableHTTPTransport.new(server, stateless: true, enable_json_response: true,
        dns_rebinding_protection: false, serve_subscriptions_listen: false, max_request_bytes: MOST_BYTES).handle_request(rack_request)
    end

    private

    def server
      ::MCP::Server.new(name: "radiant", title: title, version: VERSION, instructions: Briefing.text(suggesting: abilities.any?(&:suggestion?)), tools: tools,
        capabilities: { tools: {} })
    end

    def abilities = (@abilities ||= RadiantAssistant.abilities_for(@connection))
    def title = [::Radiant::Config["site.title"].presence, "Radiant"].compact.join(" - ")

    def tools
      abilities.map do |ability|
        run = method(:run)
        ::MCP::Tool.define(
          name: ability.name, title: ability.title, description: ability.description,
          input_schema: { type: "object", properties: ability.input, additionalProperties: false }.merge(ability.required.any? ? { required: ability.required } : {}),
          annotations: { title: ability.title, read_only_hint: ability.lookup?, destructive_hint: false, idempotent_hint: ability.lookup?, open_world_hint: false }
        ) { |**input| run.call(ability, input.except(:server_context)) }
      end
    end

    def run(ability, input)
      Use.record(@connection, ability, input)
      answer = ability.call(input, Context.new(@connection))
      # Not to_json, which Rails makes write < and > as codes, for web pages.
      reply(answer.is_a?(String) ? answer : JSON.generate(answer.as_json))
    rescue Refusal => e
      reply(e.message, error: true)
    rescue StandardError => e
      # The site's log has the details; the assistant isn't told them.
      Rails.logger.error("Assistant: #{ability.name} failed with #{e.class} at #{e.backtrace&.first}")
      reply("That didn't work, because of a fault on the site. Its administrator can find the details in the site's log.", error: true)
    end

    def reply(text, error: false) = ::MCP::Tool::Response.new([{ type: "text", text: text }], error: error)
  end
end
