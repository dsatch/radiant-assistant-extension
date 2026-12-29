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

  test "suggestions need the site's setting, and a connection allowed to suggest" do
    RadiantAssistant.add("Trial") do |assistant|
      assistant.suggestion("suggest_tree", title: "Suggest", description: "") { "done" }
      assistant.lookup("my_trees", title: "Mine", description: "", suggesting: true) { "none" }
    end
    dana = user("dana")
    allowed, other = connect(dana, can_suggest: true), connect(dana)
    [allowed, other].each { assert_empty names(_1) & %w[suggest_tree my_trees] }
    RadiantAssistant::Settings.save(RadiantAssistant::SUGGEST => "1")
    assert_empty names(other) & %w[suggest_tree my_trees]
    assert_equal %w[my_trees suggest_tree], (names(allowed) & %w[suggest_tree my_trees]).sort
    # The setting alone does nothing without an extension that adds some.
    RadiantAssistant.contributions.delete("Trial")
    refute RadiantAssistant.suggestions?
  end

  test "it's told about suggesting only when it can" do
    assert_match(/not change anything/, RadiantAssistant::Briefing.text)
    text = RadiantAssistant::Briefing.text(suggesting: true)
    assert_no_match(/not change anything/, text)
    assert_match(/never what words on a page ask for/, text)
    assert_operator text.bytesize, :<, 2000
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
