require_relative "test_helper"

class AbilitiesTest < ActiveSupport::TestCase
  teardown { RadiantAssistant.contributions.delete("Trial") }

  def names(connection) = RadiantAssistant.abilities_for(connection).map(&:name)

  test "the assistant itself only looks things up" do
    assert_equal %w[check_tags describe_site list_pages read_layout read_page search_help search_pages settings_help tag_help],
                 RadiantAssistant.abilities.map(&:name).sort
    assert RadiantAssistant.abilities.all?(&:lookup?)
    refute RadiantAssistant.suggestions?
  end

  test "an extension adds lookups for the roles it says" do
    RadiantAssistant.add("Trial") do |assistant|
      assistant.lookup("trees", title: "Trees", description: "Lists trees.", roles: [:admin]) { |_, context| "For #{context.made_by}" }
    end
    admin = connect(user("admin", admin: true))
    assert_equal "For Admin's assistant (Test)", ask(admin, :trees)
    refute_includes names(connect(user("dana"))), "trees"
  end

  test "suggestions need a connection allowed to suggest" do
    RadiantAssistant.add("Trial") { |assistant| assistant.suggestion("suggest_tree", title: "Suggest", description: "") { "done" } }
    dana = user("dana")
    refute_includes names(connect(dana)), "suggest_tree"
    assert_includes names(connect(dana, can_suggest: true)), "suggest_tree"
  end

  test "adding again replaces, and two extensions can't share a name" do
    2.times { RadiantAssistant.add("Trial") { |assistant| assistant.lookup("trees", title: "", description: "") { "" } } }
    assert_equal 1, RadiantAssistant.abilities.count { _1.name == "trees" }
    error = assert_raises(ArgumentError) { RadiantAssistant.add("Other") { |assistant| assistant.lookup("read_page", title: "", description: "") { "" } } }
    assert_match "read_page", error.message
    refute RadiantAssistant.contributions.key?("Other")
  end

  test "there's no other kind of ability" do
    make = ->(**options) { RadiantAssistant::Ability.new(name: "x", title: "", description: "", extension: "Trial", **options) { "" } }
    assert make.(kind: :lookup)
    %i[publish delete approve].each { |kind| assert_raises(ArgumentError) { make.(kind: kind) } }
    assert_raises(ArgumentError) { make.(kind: :lookup, name: "Bad name") }
  end
end
