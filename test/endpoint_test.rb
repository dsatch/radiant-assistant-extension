require_relative "test_helper"

class EndpointTest < ActionDispatch::IntegrationTest
  ADDRESS = "/admin/assistant/mcp".freeze

  setup do
    @home = page("Home", body: "Welcome")
    @dana = user("dana")
    @connection = connect(@dana)
    turn_on
    https!
  end

  def rpc(method, params = {}, token: @connection.token, **headers)
    post ADDRESS, params: { jsonrpc: "2.0", id: 1, method: method, params: params }.to_json,
         headers: { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream",
                    "Authorization" => ("Bearer #{token}" if token) }.compact.merge(headers)
    response.parsed_body
  end

  def hello = rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "test", version: "1" } })

  def call(name, **input) = rpc("tools/call", { name: name, arguments: input })["result"]

  test "connecting gives the briefing" do
    result = hello["result"]
    assert_response :success
    assert_includes result["instructions"], "This is Radiant 8"
    assert_equal ["tools"], result["capabilities"].keys
    assert_match "no-store", response.headers["Cache-Control"]
    assert_nil response.headers["Set-Cookie"]
  end

  test "the abilities say they only read" do
    tools = rpc("tools/list")["result"]["tools"]
    assert_equal 8, tools.size, "all but layouts"
    tools.each { |tool| assert_equal [true, false], tool["annotations"].values_at("readOnlyHint", "destructiveHint"), tool["name"] }
    @dana.update!(designer: true)
    assert_equal 9, rpc("tools/list")["result"]["tools"].size, "a change of role counts straight away"
  end

  test "looking something up" do
    result = call("read_page", page: "/")
    refute result["isError"]
    assert_equal "Welcome", JSON.parse(result["content"][0]["text"])["parts"][0]["text"]
    use = RadiantAssistant::Use.last
    assert_equal ["read_page", "/", @dana.id], [use.ability, use.subject, use.user_id]
    assert @connection.reload.last_used_at
  end

  test "tags come back readable" do
    @home.parts.first.update!(content: "<r:title /> & \"more\"")
    text = call("read_page", page: "/")["content"][0]["text"]
    assert_includes text, "<r:title /> & "
  end

  test "refusals and faults are answered without details" do
    result = call("read_page", page: "/nowhere")
    assert result["isError"]
    assert_match "no page at /nowhere", result["content"][0]["text"]
    RadiantAssistant.add("Trial") { |assistant| assistant.lookup("broken", title: "Broken", description: "") { raise "the password is hunter2" } }
    result = call("broken")
    assert result["isError"]
    assert_match "fault on the site", result["content"][0]["text"]
    refute_includes response.body, "hunter2"
    result = call("read_layout")
    assert_nil result, "not theirs to use"
    assert response.parsed_body["error"]
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end

  test "input that doesn't fit is refused" do
    [{}, { page: ["/"] }, { page: "/", sneaky: 1 }].each do |input|
      answer = rpc("tools/call", { name: "read_page", arguments: input })
      assert answer["error"] || answer["result"]["isError"], input.inspect
    end
  end

  test "a request that's too long is refused" do
    rpc("tools/call", { name: "check_tags", arguments: { text: "x" * 1_000_001 } })
    assert_response :content_too_large
  end

  test "nothing without a token that works" do
    [nil, "wrong", @connection.token_digest].each do |token|
      rpc("tools/list", token: token)
      assert_response :unauthorized
      assert_match(/\ABearer /, response.headers["WWW-Authenticate"])
    end
    @connection.destroy
    rpc("tools/list")
    assert_response :unauthorized
  end

  test "being signed in to the admin isn't enough" do
    post "/admin/login", params: { username_or_email: "dana", password: AssistantTests::PASSWORD }
    rpc("tools/list", token: nil)
    assert_response :unauthorized
  end

  test "nothing at all when it's off" do
    RadiantAssistant::Settings.save(RadiantAssistant::ON => "0")
    rpc("tools/list")
    assert_response :not_found
  end

  test "only over https, except on this computer" do
    https!(false)
    rpc("tools/list", "REMOTE_ADDR" => "203.0.113.5")
    assert_response :forbidden
    rpc("tools/list")
    assert_response :success
  end

  test "only by POST, and not too often" do
    get ADDRESS, headers: { "Authorization" => "Bearer #{@connection.token}" }
    assert_response :method_not_allowed
    travel_to Time.current.beginning_of_minute do
      RadiantAssistant::Endpoint::PER_MINUTE.times { Rails.cache.increment("radiant_assistant/#{@connection.id}/#{Time.current.to_i / 60}", 1) }
      rpc("tools/list")
      assert_response :too_many_requests
    end
  end

  test "what's asked isn't written to the site's log" do
    log = StringIO.new
    logger = Rails.logger
    Rails.logger = ActionController::Base.logger = Logger.new(log)
    call("search_pages", words: "very private words")
    refute_includes log.string, "very private words"
    refute_includes log.string, @connection.token
  ensure
    Rails.logger = ActionController::Base.logger = logger
  end
end
