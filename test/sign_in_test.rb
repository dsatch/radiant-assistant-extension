require_relative "test_helper"

# Connecting as Claude does: finding where to sign in, asking the person, then
# swapping the code for a pass and renewing it.
class SignInTest < ActionDispatch::IntegrationTest
  CLAUDE = "https://claude.ai/oauth/mcp-oauth-client-metadata".freeze
  CLAUDE_CODE = "https://claude.ai/oauth/claude-code-client-metadata".freeze
  BACK = "https://claude.ai/api/mcp/auth_callback".freeze
  SITE = "https://www.example.com".freeze
  ADDRESS = "#{SITE}/admin/assistant/mcp".freeze
  VERIFIER = "v" * 64

  setup do
    @home = page("Home", body: "Welcome")
    @dana = user("dana")
    turn_on
    https!
    AppPages::FETCHED.clear
  end

  def log_in(user = @dana)
    get "/admin/logout"
    post "/admin/login", params: { username_or_email: user.login, password: AssistantTests::PASSWORD }
  end

  def request_params(**changes)
    { client_id: CLAUDE, redirect_uri: BACK, response_type: "code", state: "s1", scope: "look_up", resource: ADDRESS,
      code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(VERIFIER), padding: false), code_challenge_method: "S256" }.merge(changes).compact
  end

  # Gives what the app is sent back with.
  def approve(**changes)
    post "/admin/assistant/authorize", params: request_params(**changes)
    response.redirect? ? Rack::Utils.parse_query(URI(response.location).query) : {}
  end

  def swap(code, **changes)
    post "/admin/assistant/token", params: { grant_type: "authorization_code", client_id: CLAUDE, redirect_uri: BACK, code: code, code_verifier: VERIFIER, resource: ADDRESS }.merge(changes).compact
    response.parsed_body
  end

  def renew(pass, **changes)
    post "/admin/assistant/token", params: { grant_type: "refresh_token", client_id: CLAUDE, refresh_token: pass["refresh_token"], resource: ADDRESS }.merge(changes)
    response.parsed_body
  end

  def connected(**changes)
    log_in
    swap(approve(**changes)["code"], **changes.slice(:client_id, :redirect_uri))
  end

  def look_up(pass, headers: {})
    post "/admin/assistant/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name: "read_page", arguments: { page: "/" } } }.to_json,
         headers: { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream", "Authorization" => "Bearer #{pass['access_token']}" }.merge(headers)
    response.status
  end

  test "an app finds its own way to the sign-in" do
    post "/admin/assistant/mcp"
    assert_response :unauthorized
    address = response.headers["WWW-Authenticate"][/resource_metadata="([^"]+)"/, 1]
    assert_match 'scope="look_up"', response.headers["WWW-Authenticate"]
    refute_match "error=", response.headers["WWW-Authenticate"]

    get address
    information = response.parsed_body
    assert_equal [ADDRESS, [SITE], ["look_up"]], information.values_at("resource", "authorization_servers", "scopes_supported")

    get "/.well-known/oauth-authorization-server"
    server = response.parsed_body
    assert_equal SITE, server["issuer"]
    assert_equal ["#{SITE}/admin/assistant/authorize", "#{SITE}/admin/assistant/token"], server.values_at("authorization_endpoint", "token_endpoint")
    assert_equal [["none"], ["S256"], true, true],
                 server.values_at("token_endpoint_auth_methods_supported", "code_challenge_methods_supported", "client_id_metadata_document_supported", "authorization_response_iss_parameter_supported")
    assert_equal %w[authorization_code refresh_token], server["grant_types_supported"].sort
    assert_nil server["registration_endpoint"]
    assert_nil server["introspection_endpoint"]
  end

  test "logging in, allowing it, and looking something up" do
    Radiant::Config["site.title"] = "Kauri Club"
    get "/admin/assistant/authorize", params: request_params
    assert_redirected_to "/admin/login"
    assert_empty AppPages::FETCHED, "nothing is fetched for somebody who isn't logged in"
    post "/admin/login", params: { username_or_email: "dana", password: AssistantTests::PASSWORD }
    follow_redirect!
    assert_select "h1", "Let Claude look things up on Kauri Club?"
    assert_select "title", "Let Claude look things up on Kauri Club?"
    assert_select "body.single_form"
    assert_select "#approve", /logged in as Dana \(dana\).*can't change anything/m
    assert_select "#from", /claude\.ai/
    assert_select "#allow[data-turbo=false], #refuse[data-turbo=false]", 2
    assert_equal ["frame-ancestors 'none'", "DENY"], response.headers.values_at("Content-Security-Policy", "X-Frame-Options")
    assert_equal 0, RadiantAssistant::Connection.count, "not before it's allowed"

    fields = css_select("#allow input[type=hidden]").to_h { [_1["name"], _1["value"]] }
    post "/admin/assistant/authorize", params: fields
    answer = URI(response.location)
    assert_equal BACK, "#{answer.scheme}://#{answer.host}#{answer.path}"
    back = Rack::Utils.parse_query(answer.query)
    assert_equal ["s1", SITE], back.values_at("state", "iss")

    pass = swap(back["code"])
    assert_response :success
    assert_equal ["Bearer", 3600, "look_up"], pass.values_at("token_type", "expires_in", "scope")
    assert_match "no-store", response.headers["Cache-Control"]
    assert_equal 200, look_up(pass)
    assert_equal [@dana.id, "read_page"], RadiantAssistant::Use.last.values_at(:user_id, :ability)

    connection = RadiantAssistant::Connection.sole
    assert_equal ["Claude", @dana, false, nil], [connection.name, connection.user, connection.can_suggest?, connection.token_digest]
    get "/admin/assistant"
    assert_select "#connections tbody tr", 1
    assert_select "#connections td", "Signing in"
  end

  test "an app may suggest only if the box is ticked, each time it's allowed" do
    log_in
    get "/admin/assistant/authorize", params: request_params
    assert_select "[name=can_suggest]", 0
    fields = css_select("#allow input[type=hidden]").to_h { [_1["name"], _1["value"]] }
    post "/admin/assistant/authorize", params: fields.merge(can_suggest: "1")
    refute RadiantAssistant::Connection.sole.can_suggest?, "the site doesn't allow it"

    RadiantAssistant.add("Trial") { |assistant| assistant.suggestion("suggest_tree", title: "Suggest", description: "") { "done" } }
    RadiantAssistant::Settings.save(RadiantAssistant::SUGGEST => "1")
    get "/admin/assistant/authorize", params: request_params
    assert_select "#allow input[type=checkbox][name=can_suggest]:not([checked])"
    assert_select "#refuse [name=can_suggest]", 0
    assert_select "#approve", /can't change the site/
    post "/admin/assistant/authorize", params: fields.merge(can_suggest: "1")
    assert RadiantAssistant::Connection.sole.can_suggest?
    get "/admin/assistant/authorize", params: request_params
    assert_select "#allow input[name=can_suggest][checked]"
    post "/admin/assistant/authorize", params: fields
    refute RadiantAssistant::Connection.sole.can_suggest?
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end

  test "saying no" do
    log_in
    delete "/admin/assistant/authorize", params: request_params
    assert_match %r{\A#{Regexp.escape(BACK)}\?.*error=access_denied}, response.location
    assert_equal [0, 0], [RadiantAssistant::Connection.count, RadiantAssistant::SignIn::Grant.count]
  end

  test "it's always asked, even about an app that was allowed before" do
    connected
    get "/admin/assistant/authorize", params: request_params
    assert_response :success
    assert_select "#allow"
  end

  test "allowing it again keeps one connection" do
    first = connected
    second = connected
    assert_equal 1, RadiantAssistant::Connection.count
    assert_equal [200, 200], [look_up(first), look_up(second)]
  end

  test "Claude Code signs in from the person's own computer, on any port" do
    log_in
    here = { client_id: CLAUDE_CODE, redirect_uri: "http://localhost:3118/callback" }
    get "/admin/assistant/authorize", params: request_params(**here)
    assert_select "#from", /program on this computer/
    pass = connected(**here)
    assert_equal 200, look_up(pass)
    assert_equal "Claude Code", RadiantAssistant::Connection.last.name
  end

  test "only apps on the list, and only as themselves" do
    log_in
    ["https://evil.example.com/app", "https://claude.ai.evil.example.com/app", "http://claude.ai/oauth/mcp-oauth-client-metadata",
     "https://claude.ai:8443/x", "https://claude.ai@evil.example.com/app", "https://127.0.0.1/app", "claude"].each do |address|
      get "/admin/assistant/authorize", params: request_params(client_id: address)
      assert_select "#reason", "invalid_client", address
      assert_select "#allow", 0
      approve(client_id: address)
      refute response.redirect?, address
    end
    assert_empty AppPages::FETCHED, "an address that isn't on the list is never fetched"

    # A page on claude.ai that claims another page's name.
    get "/admin/assistant/authorize", params: request_params(client_id: "https://claude.ai/oauth/pretend", redirect_uri: "https://evil.example.com/callback")
    assert_select "#reason", "invalid_client"
    assert_equal 0, RadiantAssistant::Connection.count
  end

  test "codes go only where the app's maker says" do
    log_in
    ["https://evil.example.com/callback", "#{BACK}/..", "https://claude.ai/api/mcp/auth_callback?x=1", "http://localhost:3000/callback"].each do |address|
      get "/admin/assistant/authorize", params: request_params(redirect_uri: address)
      refute response.redirect?, address
      assert_select "#allow", 0
      delete "/admin/assistant/authorize", params: request_params(redirect_uri: address)
      refute response.redirect?, "not even to say no"
    end
  end

  test "a request has to be complete, and for this site's assistant" do
    log_in
    { code_challenge: nil, code_challenge_method: "plain", resource: "#{SITE}/admin", scope: "write", response_type: "token" }.each do |name, value|
      refute approve(name => value).key?("code"), name.to_s
      assert_equal 0, RadiantAssistant::SignIn::Grant.count, name.to_s
    end
    refute approve(resource: nil).key?("code")
    refute approve(resource: "https://other.example.com/admin/assistant/mcp").key?("code")
    assert_equal 0, RadiantAssistant::Connection.count
  end

  test "a code works once, for the app that has its secret" do
    log_in
    code = approve["code"]
    swap(code, code_verifier: "w" * 64)
    assert_equal "invalid_grant", response.parsed_body["error"]
    swap(code, code_verifier: nil)
    assert_response :bad_request
    swap(code, client_id: CLAUDE_CODE)
    assert response.client_error?

    code = approve["code"]
    pass = swap(code)
    assert_equal 200, look_up(pass)
    assert_equal "invalid_grant", swap(code)["error"]

    code = approve["code"]
    travel 6.minutes
    assert_equal "invalid_grant", swap(code)["error"]
  end

  test "a pass lasts an hour, and a renewal is finished once the new pass is used" do
    pass = connected
    travel 61.minutes
    assert_equal 401, look_up(pass)
    assert_match 'error="invalid_token"', response.headers["WWW-Authenticate"]

    renewed = renew(pass)
    assert_response :success
    refute_equal pass["refresh_token"], renewed["refresh_token"]
    again = renew(pass)
    assert_response :success, "the reply might not have arrived"
    assert_equal 200, look_up(again)
    assert_equal "invalid_grant", renew(pass)["error"]
    assert_equal "invalid_client", renew(again, client_id: "https://evil.example.com/app")["error"]
    assert_includes %w[invalid_grant invalid_client], renew(again, client_id: CLAUDE_CODE)["error"]
  end

  test "a pass is only for the assistant, at this address" do
    pass = connected
    get "/admin/logout"
    get "/admin/pages", headers: { "Authorization" => "Bearer #{pass['access_token']}" }
    assert_redirected_to "/admin/login"
    get "/admin/pages.json", headers: { "Authorization" => "Bearer #{pass['access_token']}" }
    refute response.successful?
    assert_equal 401, look_up({ "access_token" => pass["refresh_token"] })
    assert_equal 401, look_up(pass, headers: { "Host" => "other.example.com" })
    assert_equal 200, look_up(pass)
  end

  test "a new password, a removed connection and a removed login each end it" do
    endings = {
      "password" => -> { User.find(@dana.id).update!(password: "Totara-2026", password_confirmation: "Totara-2026") },
      "connection" => -> { delete "/admin/assistant/connections/#{RadiantAssistant::Connection.sole.id}" },
      "login" => -> { User.where(id: @dana.id).delete_all }
    }
    endings.each do |name, ending|
      pass = connected
      unswapped = approve["code"]
      assert_equal 200, look_up(pass), name
      ending.call
      assert_equal 401, look_up(pass), name
      assert_equal "invalid_grant", renew(pass)["error"], name
      assert_equal "invalid_grant", swap(unswapped)["error"], name
      assert_equal [0, 0, 0], [RadiantAssistant::Connection, RadiantAssistant::SignIn::Pass, RadiantAssistant::SignIn::Grant].map(&:count), name
      @dana.reload.update!(password: AssistantTests::PASSWORD, password_confirmation: AssistantTests::PASSWORD) unless name == "login"
    end
  end

  test "connecting again after a new password doesn't bring the old passes back" do
    old = connected
    User.find(@dana.id).update!(password: "Totara-2026", password_confirmation: "Totara-2026")
    User.find(@dana.id).update!(password: AssistantTests::PASSWORD, password_confirmation: AssistantTests::PASSWORD)
    new = connected
    assert_equal [401, 200], [look_up(old), look_up(new)]
    assert_equal "invalid_grant", renew(old)["error"]
  end

  test "it ends after 90 days without a lookup, renewed or not" do
    pass = connected
    look_up(pass)
    travel 89.days
    pass = renew(pass)
    assert_equal 200, look_up(pass)
    travel 89.days
    pass = renew(pass)
    assert_response :success
    travel 2.days
    assert_equal "invalid_grant", renew(pass)["error"]
    assert_equal 0, RadiantAssistant::Connection.count
  end

  test "an app taken off the list stops straight away" do
    pass = connected
    Radiant::Config["assistant.apps"] = "chatgpt.com"
    assert_equal 401, look_up(pass)
    assert response.headers["WWW-Authenticate"]
    renew(pass)
    assert response.client_error?
    Radiant::Config["assistant.apps"] = ""
    assert_empty RadiantAssistant::SignIn.apps
  end

  test "nothing's there while it's off, or without https" do
    pass = connected
    code = approve["code"]
    RadiantAssistant::Settings.save("assistant.on?" => "0")
    ["/.well-known/oauth-protected-resource", "/.well-known/oauth-protected-resource/admin/assistant/mcp", "/.well-known/oauth-authorization-server",
     "/admin/assistant/authorize?#{request_params.to_query}"].each do |address|
      get address
      assert_response :not_found, address
    end
    swap(code)
    assert_response :not_found
    renew(pass)
    assert_response :not_found
    turn_on
    https!(false)
    get "/admin/assistant/authorize", params: request_params, headers: { "REMOTE_ADDR" => "203.0.113.5" }
    refute response.successful?
    post "/admin/assistant/token", params: { grant_type: "refresh_token", client_id: CLAUDE, refresh_token: pass["refresh_token"] }, headers: { "REMOTE_ADDR" => "203.0.113.5" }
    assert_response :forbidden
  end

  test "a browser can press Allow, and another website can't" do
    log_in
    ActionController::Base.allow_forgery_protection = true
    assert_empty approve
    get "/admin/assistant/authorize", params: request_params
    fields = css_select("#allow input[type=hidden]").to_h { [_1["name"], _1["value"]] }
    # What a browser says of where a form came from depends on the page's policy.
    from = response.headers["Referrer-Policy"] == "no-referrer" ? "null" : SITE
    post "/admin/assistant/authorize", params: fields, headers: { "Origin" => "https://evil.example.com" }
    refute response.redirect?
    assert_equal 0, RadiantAssistant::SignIn::Grant.count
    post "/admin/assistant/authorize", params: fields, headers: { "Origin" => from }
    assert_match(/[?&]code=/, response.location)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "passes and codes are kept as digests, and out of the log" do
    log = StringIO.new
    old = Rails.logger
    loggers = [ActionController::Base, ActionController::API].to_h { [_1, _1.logger] }
    Rails.logger = ActiveSupport::Logger.new(log)
    loggers.each_key { _1.logger = Rails.logger }
    log_in
    code = approve["code"]
    pass = swap(code)
    renewed = renew(pass)
    look_up(renewed)
    refute_empty log.string
    kept = RadiantAssistant::SignIn::Pass.all.map(&:attributes).to_s + RadiantAssistant::SignIn::Grant.all.map(&:attributes).to_s
    [code, *pass.values_at("access_token", "refresh_token"), *renewed.values_at("access_token", "refresh_token")].each do |secret|
      refute_includes log.string, secret
      refute_includes kept, secret
    end
  ensure
    Rails.logger = old
    loggers.each { |owner, logger| owner.logger = logger }
  end

  test "not too often" do
    freeze_time
    60.times { post "/admin/assistant/token", params: { grant_type: "refresh_token" } }
    post "/admin/assistant/token", params: { grant_type: "refresh_token" }
    assert_response :too_many_requests
    log_in
    20.times { get "/admin/assistant/authorize", params: request_params }
    get "/admin/assistant/authorize", params: request_params
    assert_response :too_many_requests
  end

  test "an app can give up its pass" do
    pass = connected
    post "/admin/assistant/revoke", params: { token: pass["access_token"], client_id: CLAUDE }
    assert_response :success
    assert_equal 401, look_up(pass)
  end
end
