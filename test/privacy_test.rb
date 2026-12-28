require_relative "test_helper"

# What an assistant must never be told.
class PrivacyTest < ActiveSupport::TestCase
  setup do
    @home = page("Home", body: "Welcome")
    @open = page("Open", parent: @home, body: "moa")
    @draft = page("Draft plans", parent: @home, status: 1, body: "moa")
    @hidden = page("Hidden notes", parent: @home, status: 101, body: "moa")
    @later = page("Later news", parent: @home, status: 90, published_at: 2.days.from_now, body: "moa")
    @members = page("Members", parent: @home, body: "moa")
    @minutes = page("Minutes", parent: @members, body: "moa")
    group = RadiantReader::Group.create!(name: "Members")
    RadiantReader::Permission.create!(group_id: group.id, permitted_type: "Page", permitted_id: @members.id)
    @private = [@draft, @hidden, @later, @members, @minutes]
    @connection = connect(user("admin", admin: true))
  end

  test "unpublished pages and pages limited to groups are left out, even for administrators" do
    turn_on
    everything = [ask(@connection, :list_pages, levels: 10), ask(@connection, :search_pages, words: "moa"), ask(@connection, :search_pages, page_type: "Page")]
    assert_equal ["Open"], everything[1]["pages"].map { _1["title"] }
    @private.each do |page|
      refute_includes everything.to_json, page.title
      [page.id.to_s, page.path].each do |wanted|
        [[:read_page, { page: wanted }], [:list_pages, { below: wanted }]].each do |name, input|
          message = refusal(@connection, name, **input)
          assert_equal refusal(@connection, name, **input.transform_values { "/nowhere" }).sub("/nowhere", wanted), message,
                       "the answer is the same as for a page that isn't there"
        end
      end
    end
    assert_equal 1, ask(@connection, :list_pages)["pages"][0]["pages_below"], "not counted either"
    assert_match "aren't shown", everything[0]["note"]
  end

  test "a limit stored under a page's own type counts" do
    limited = page("Lost", parent: @home, class_name: "FileNotFoundPage", body: "moa")
    RadiantReader::Permission.create!(group_id: RadiantReader::Group.first.id, permitted_type: "FileNotFoundPage", permitted_id: limited.id)
    refute_includes ask(@connection, :list_pages).to_json, "Lost"
  end

  test "an administrator can open them up" do
    turn_on(private_pages: true)
    assert_equal 6, ask(@connection, :search_pages, words: "moa")["found"]
    minutes = ask(@connection, :read_page, page: "/members/minutes")
    assert minutes["limited"]
    assert_equal "Draft", ask(@connection, :read_page, page: @draft.id.to_s)["status"]
    assert_nil ask(@connection, :list_pages)["note"]
  end

  test "the scheduler's pages that aren't on the site, and an extension's own private pages" do
    old = page("Old", parent: @home, body: "moa")
    old.define_singleton_method(:on_site?) { false }
    refute RadiantAssistant::Lookups.on_site?(old)
    assert RadiantAssistant::Lookups.on_site?(@open)
    below = page("Below open", parent: @open)
    RadiantAssistant.add("Trial") { |assistant| assistant.private_pages { |pages| pages.select { _1.title == "Open" }.map(&:id) } }
    answer = ask(@connection, :list_pages, levels: 5).to_json
    refute_includes answer, @open.title
    refute_includes answer, below.title
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end

  test "who a form is emailed to isn't shown or searched, even with private pages open" do
    turn_on(private_pages: true)
    page("Contact", parent: @home, body: "Write to us", Mailer: "recipients: secretary@example.nz")
    answer = ask(@connection, :read_page, page: "/contact")
    refute_includes answer.to_json, "secretary"
    assert_equal ["Write to us"], answer["parts"].filter_map { _1["text"] }
    refute_includes ask(@connection, :read_page, page: "/contact", part: "mailer").to_json, "secretary"
    assert_equal 0, ask(@connection, :search_pages, words: "secretary")["found"]
  end

  test "nothing about people comes back from any lookup" do
    turn_on(private_pages: true)
    @open.update_columns(created_by_id: User.first.id)
    inputs = { read_page: { page: "/open" }, check_tags: { text: "<r:title />" }, search_pages: { words: "moa" }, search_help: { words: "password email" } }
    RadiantAssistant.abilities_for(@connection).each do |ability|
      answer = ask(@connection, ability.name, **inputs.fetch(ability.name.to_sym, {})).to_json
      [User.first.email, User.first.password_digest, @connection.token, @connection.token_digest].each { refute_includes answer, _1 }
    end
  end

  test "a lookup can't change the database" do
    RadiantAssistant.add("Trial") { |assistant| assistant.lookup("meddle", title: "Meddle", description: "") { Page.first.update!(title: "Changed") } }
    assert_raises(ActiveRecord::ReadOnlyError) { ask(@connection, :meddle) }
    assert_equal "Home", Page.first.reload.title
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end
end
