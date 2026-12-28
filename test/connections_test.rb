require_relative "test_helper"

class ConnectionsTest < ActiveSupport::TestCase
  setup { @dana = user("dana") }

  def found(connection) = RadiantAssistant::Connection.for_token(connection.token)

  test "the token works, and isn't kept" do
    connection = connect(@dana)
    assert_equal connection, found(connection)
    refute_includes RadiantAssistant::Connection.find(connection.id).attributes.values.map(&:to_s).join, connection.token
    assert_nil RadiantAssistant::Connection.find(connection.id).token
    [nil, "", "radiant_wrong", connection.token_digest].each { assert_nil RadiantAssistant::Connection.for_token(_1) }
  end

  test "a new password ends it, however it was changed" do
    first = connect(@dana)
    @dana.update!(password: "Totara-2026", password_confirmation: "Totara-2026")
    assert_nil found(first)
    assert_equal 0, RadiantAssistant::Connection.count
    second = connect(@dana)
    User.where(id: @dana.id).update_all(password_digest: BCrypt::Password.create("Matai-2026", cost: 4))
    assert_empty RadiantAssistant::Connection.current
    assert_nil found(second)
  end

  test "changing anything else about somebody doesn't" do
    connection = connect(@dana)
    @dana.update!(name: "Dana K", email: "new@example.nz")
    assert_equal connection, found(connection)
  end

  test "removing the login ends it, even behind Rails' back" do
    connection = connect(@dana)
    @dana.destroy
    assert_equal 0, RadiantAssistant::Connection.count
    connection = connect(user("kim"))
    User.where(login: "kim").delete_all
    assert_nil found(connection)
  end

  test "a key ends after 90 days without a lookup" do
    connection = connect(@dana)
    travel 89.days
    RadiantAssistant::Connection.for_token(connection.token).used!
    travel 89.days
    assert RadiantAssistant::Connection.for_token(connection.token)
    travel 2.days
    assert_nil RadiantAssistant::Connection.for_token(connection.token)
    assert_equal 0, RadiantAssistant::Connection.count
  end

  test "it needs a name" do
    refute connect(@dana).tap { _1.name = "" }.valid?
    connection = RadiantAssistant::Connection.start(user: @dana, name: " ")
    refute connection.persisted?
    assert_nil connection.token
  end

  test "lookups are recorded for 30 days, without anybody's words" do
    connection = connect(@dana)
    old = RadiantAssistant::Use.create!(connection_name: "Old", ability: "read_page", created_at: 31.days.ago)
    abilities = RadiantAssistant.abilities.index_by(&:name)
    RadiantAssistant::Use.record(connection, abilities["search_pages"], { words: "private words", tag: "title" })
    RadiantAssistant::Use.record(connection, abilities["search_help"], { words: "private words" })
    RadiantAssistant::Use.record(connection, abilities["read_page"], { page: "/about" })
    refute RadiantAssistant::Use.exists?(old.id)
    assert_equal ["tag title", nil, "/about"], RadiantAssistant::Use.order(:id).pluck(:subject)
    assert_equal ["Dana's assistant (Test)"], RadiantAssistant::Use.distinct.pluck(:connection_name)
    connection.destroy
    assert_equal 3, RadiantAssistant::Use.count, "the record outlives the connection"
  end
end
