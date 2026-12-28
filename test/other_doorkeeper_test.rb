# A site that already uses Doorkeeper for something of its own: signing in
# isn't offered, its own set-up is left alone, and keys go on working.
require "active_support/lazy_load_hooks"
ActiveSupport.on_load(:before_initialize) do
  require "doorkeeper"
  Doorkeeper.configure do
    orm :active_record
    resource_owner_authenticator { nil }
    issuer "https://its-own.example.com"
  end
end
require_relative "test_helper"

class OtherDoorkeeperTest < ActionDispatch::IntegrationTest
  test "keys only, and the site's own set-up as it was" do
    page("Home")
    dana = user("dana")
    turn_on
    refute RadiantAssistant::SignIn.ready?
    assert_equal ["https://its-own.example.com", "Doorkeeper::AccessToken"], [Doorkeeper.config.issuer, Doorkeeper.config.access_token_class.to_s]

    https!
    post "/admin/assistant/mcp"
    assert_equal "Bearer", response.headers["WWW-Authenticate"]
    get "/admin/assistant/authorize"
    assert_response :not_found
    assert RadiantAssistant::Connection.for_token(connect(dana).token)
    assert_nil RadiantAssistant::Connection.for_token("nonsense")

    post "/admin/login", params: { username_or_email: "dana", password: AssistantTests::PASSWORD }
    get "/admin/assistant"
    assert_select "#sign_in", /already uses Doorkeeper/
    assert_select "#setting_apps", 0
    assert_select "#new_connection"
  end
end
