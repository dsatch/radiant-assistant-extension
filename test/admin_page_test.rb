require_relative "test_helper"

class AdminPageTest < ActionDispatch::IntegrationTest
  setup do
    page("Home")
    @admin = user("admin", admin: true)
    @dana = user("dana")
  end

  def sign_in(user)
    get "/admin/logout"
    post "/admin/login", params: { username_or_email: user.login, password: AssistantTests::PASSWORD }
    assert_response :redirect
  end

  test "it's off to begin with, and only administrators turn it on" do
    refute RadiantAssistant.on?
    get "/admin/assistant"
    assert_redirected_to "/admin/login"
    sign_in @dana
    get "/admin/assistant"
    assert_select "#assistant_off"
    assert_select "#assistant_settings, #new_connection", 0
    patch "/admin/assistant", params: { settings: { "assistant.on?" => "1" } }
    refute RadiantAssistant.on?

    sign_in @admin
    get "/admin/assistant"
    assert_select "#new_connection", 0
    patch "/admin/assistant", params: { settings: { "assistant.on?" => "1", "assistant.read_private_pages?" => "0", "site.title" => "Hacked" } }
    assert RadiantAssistant.on?
    refute RadiantAssistant.read_private_pages?
    assert_nil Radiant::Config["site.title"]
    follow_redirect!
    assert_select "#setting_on[checked]"
    assert_select "#setting_read_private_pages:not([checked])"
    assert_select "#new_connection input[name=can_suggest]", 0, "nothing suggests yet"
  end

  test "administrators choose which apps may sign in" do
    turn_on
    sign_in @admin
    get "/admin/assistant"
    assert_select "#setting_apps[value='claude.ai, chatgpt.com']"
    assert_select "#sign_in pre", "http://www.example.com/admin/assistant/mcp"
    patch "/admin/assistant", params: { settings: { "assistant.apps" => " https://Claude.ai/ claude.ai" } }
    assert_equal ["claude.ai"], RadiantAssistant::SignIn.apps
    ["localhost", "claude.ai/path", "*.ai", "127.0.0.1"].each do |wrong|
      patch "/admin/assistant", params: { settings: { "assistant.apps" => "chatgpt.com, #{wrong}", "assistant.on?" => "0" } }
      follow_redirect!
      assert_select "#error", /#{Regexp.escape(wrong)} isn't a web address/
      assert_equal ["claude.ai"], RadiantAssistant::SignIn.apps
      assert RadiantAssistant.on?, "nothing's saved"
    end
  end

  test "the menu has it for everybody" do
    sign_in @dana
    get "/admin/assistant"
    assert_select "a[href='/admin/assistant']", text: "Assistant"
  end

  test "connecting shows the token once" do
    turn_on
    sign_in @dana
    post "/admin/assistant/connections", params: { name: "My laptop", can_suggest: "1", user_id: @admin.id }
    assert_response :created
    assert_match "no-store", response.headers["Cache-Control"]
    token = css_select("#token").text
    connection = RadiantAssistant::Connection.for_token(token)
    assert_equal [@dana, "My laptop", false], [connection.user, connection.name, connection.can_suggest?]
    assert_select "pre", text: /claude mcp add .*Bearer #{Regexp.escape(token)}/
    get "/admin/assistant"
    refute_includes response.body, token
    assert_select "#connections tbody tr", 1

    post "/admin/assistant/connections", params: { name: "" }
    assert_response :unprocessable_entity
    assert_select "#made", 0
  end

  test "no connecting while it's off" do
    sign_in @dana
    post "/admin/assistant/connections", params: { name: "My laptop" }
    assert_redirected_to "/admin/assistant"
    assert_equal 0, RadiantAssistant::Connection.count
  end

  test "people see and remove their own connections, administrators everybody's" do
    turn_on
    theirs, admins = connect(@dana), connect(@admin)
    [theirs, admins].each { RadiantAssistant::Use.record(_1, RadiantAssistant.abilities.find { |a| a.name == "read_page" }, { page: "/<b>x</b>" }) }
    sign_in @dana
    get "/admin/assistant"
    assert_select "#connections tbody tr", 1
    assert_select "#connection_#{theirs.id}"
    assert_select "#uses tbody tr", 1
    assert_select "#uses b", 0
    delete "/admin/assistant/connections/#{admins.id}"
    assert_response :not_found
    delete "/admin/assistant/connections/#{theirs.id}"
    assert_equal [admins], RadiantAssistant::Connection.all.to_a

    sign_in @admin
    theirs = connect(@dana)
    get "/admin/assistant"
    assert_select "#connections tbody tr", 2
    delete "/admin/assistant/connections/#{theirs.id}"
    assert_equal [admins], RadiantAssistant::Connection.all.to_a
  end

  test "suggesting is chosen for the site, then by each person for their own connection" do
    RadiantAssistant.add("Trial") { |assistant| assistant.suggestion("suggest_tree", title: "Suggest", description: "") { "done" } }
    turn_on
    theirs = connect(@dana)
    sign_in @dana
    get "/admin/assistant"
    assert_select "[name=can_suggest]", 0
    patch "/admin/assistant/connections/#{theirs.id}", params: { can_suggest: "1" }
    assert_response :forbidden

    sign_in @admin
    get "/admin/assistant"
    assert_select "#setting_suggest:not([checked])"
    patch "/admin/assistant", params: { settings: { "assistant.suggest?" => "1" } }
    assert RadiantAssistant.suggestions?
    patch "/admin/assistant/connections/#{theirs.id}", params: { can_suggest: "1" }
    assert_response :forbidden, "not for somebody else"

    sign_in @dana
    get "/admin/assistant"
    assert_select "#new_connection input[name=can_suggest]:not([checked])"
    patch "/admin/assistant/connections/#{theirs.id}", params: { can_suggest: "1" }
    assert theirs.reload.can_suggest?
    post "/admin/assistant/connections", params: { name: "Laptop", can_suggest: "1" }
    assert RadiantAssistant::Connection.last.can_suggest?
    patch "/admin/assistant/connections/#{connect(@admin).id}", params: { can_suggest: "0" }
    assert_response :not_found

    sign_in @admin
    patch "/admin/assistant/connections/#{theirs.id}", params: { can_suggest: "0" }
    refute theirs.reload.can_suggest?, "an administrator can stop anybody's"
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end
end
