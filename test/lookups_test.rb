require_relative "test_helper"

class LookupsTest < ActiveSupport::TestCase
  setup do
    @layout = Layout.create!(name: "Normal", content: "<html><r:content /><r:snippet name=\"footer\" /></html>")
    @home = page("Home", layout: @layout, body: "Welcome <r:title />")
    @news = page("News", parent: @home, body: "<r:children:each limit=\"5\"><r:link /></r:children:each>\nkauri", fields: { Keywords: "timber" })
    @about = page("About", parent: @home, body: "Kauri and rimu <r:snippet name=\"footer\" />", mailer: "recipients: secretary@example.nz")
    @connection = connect(user("dana"))
    @admin = connect(user("admin", admin: true))
    @designer = connect(user("des", designer: true))
  end

  def titles(answer) = answer["pages"].map { _1["title"] }

  test "the site summary" do
    summary = ask(@connection, :describe_site)
    assert_includes summary["radiant"], Radiant::Version.to_s
    assert_includes summary["extensions"].map { _1["name"] }, "Assistant"
    assert summary["extensions"].none? { _1.key?("version") }, "versions are on the administrators' Extensions page"
    assert ask(@admin, :describe_site)["extensions"].first.key?("version")
    assert_includes summary["page_types"].map { _1["name"] }, "Page"
    assert_equal "left out", summary["unpublished_and_private_pages"]
  end

  test "the page tree, whole and below a page" do
    all = ask(@connection, :list_pages)
    assert_equal %w[Home News About], titles(all)
    assert_equal ["/", "/news/", "/about/"], all["pages"].map { _1["address"] }
    assert_equal "Normal", all["pages"][0]["layout"]
    assert_equal "Normal (from the page above)", all["pages"][1]["layout"]
    assert_equal 2, all["pages"][0]["pages_below"]
    assert_equal %w[Home], titles(ask(@connection, :list_pages, levels: 1))
    page("Deep", parent: @news)
    assert_equal %w[Deep], titles(ask(@connection, :list_pages, below: "/news"))
    assert_equal %w[Deep], titles(ask(@connection, :list_pages, below: @news.id.to_s))
  end

  test "reading a page by address, whole address or id" do
    ["/news/", "news", "/NEWS", "https://example.nz/news/?page=2", @news.id.to_s].each do |wanted|
      answer = ask(@connection, :read_page, page: wanted)
      assert_equal "News", answer["title"], wanted
      assert_equal({ "Keywords" => "timber" }, answer["fields"])
      assert_includes answer["parts"][0]["text"], "<r:children:each limit=\"5\">", "tags as written, not run"
    end
    assert_equal "Home", ask(@connection, :read_page, page: "/")["title"]
  end

  test "a long part is read in pieces" do
    long = page("Long", parent: @home, body: ("0123456789" * 4500))
    first = ask(@connection, :read_page, page: "/long")["parts"][0]
    assert_equal [20_000, 20_000, 45_000], [first["text"].length, first["read_on_from"], first["length"]]
    last = ask(@connection, :read_page, page: "/long", part: "BODY", from: 40_000)["parts"][0]
    assert_equal long.part(:body).content[40_000..], last["text"]
    assert_nil last["read_on_from"]
    assert_equal "", ask(@connection, :read_page, page: "/long", part: "body", from: 99_999)["parts"][0]["text"]
    assert_match "It has: body", refusal(@connection, :read_page, page: "/long", part: "side")
  end

  test "a page's version changes with what's written, and only then" do
    version = -> { ask(@connection, :read_page, page: "/news")["version"] }
    first = version.call
    @news.touch
    assert_equal first, version.call
    @news.parts.first.update!(content: "changed")
    second = version.call
    refute_equal first, second
    @news.fields.first.update!(content: "wood")
    third = version.call
    refute_equal second, third
    @news.update!(title: "Latest")
    refute_equal third, version.call
  end

  test "searching pages" do
    found = ->(**input) { ask(@connection, :search_pages, **input)["pages"].map { _1["title"] } }
    assert_equal %w[News About], found.(words: "KAURI")
    assert_equal %w[About], found.(words: "kauri rimu")
    assert_equal %w[News], found.(words: "timber")
    assert_equal %w[News], found.(tag: "children:each")
    assert_equal %w[News], found.(tag: "<r:children:each>")
    assert_equal [], found.(tag: "children"), "children:each isn't children"
    assert_equal %w[About], found.(snippet: "Footer")
    assert_equal %w[Home News About], found.(layout: "normal")
    assert_equal %w[Home News About], found.(page_type: "Page")
    assert_equal [], found.(words: "100%_")
    assert_match(/part body/, ask(@connection, :search_pages, words: "rimu")["pages"][0]["where"][0]["in"])
    assert_match "Say what to search for", refusal(@connection, :search_pages)
  end

  test "layouts and snippets are for designers and administrators" do
    Snippet.create!(name: "footer", content: "Our footer")
    refute_includes RadiantAssistant.abilities_for(@connection).map(&:name), "read_layout"
    [@designer, @admin].each do |allowed|
      assert_equal({ "layouts" => ["Normal"], "snippets" => ["footer"] }, ask(allowed, :read_layout))
      assert_includes ask(allowed, :read_layout, layout: "Normal")["text"], "<r:content />"
      assert_equal "Our footer", ask(allowed, :read_layout, snippet: "footer")["text"]
      assert_match "no layout called Other", refusal(allowed, :read_layout, layout: "Other")
    end
  end

  test "tag help" do
    list = ask(@connection, :tag_help)["tags"]
    assert_equal Page.tags.uniq.sort, list.keys.sort
    help = ask(@connection, :tag_help, tag: "<r:children:each")
    assert_equal "children:each", help["tag"]
    assert_includes help["help"], "limit"
    refute_match(/\A\s/, help["help"])
    assert_match(/no r:chidlren:each tag on this site.*Similar/m, refusal(@connection, :tag_help, tag: "chidlren:each"))
    assert_match "no page type called Kernel", refusal(@connection, :tag_help, page_type: "Kernel")
  end

  test "checking tags" do
    assert_match "No mistakes found", ask(@connection, :check_tags, text: "<r:children:each><r:title /></r:children:each>")
    problems = ask(@connection, :check_tags, text: "<r:nonsense />\n<r:if_url matches=\"x\">")["problems"]
    assert_equal [[1, "nonsense"], [2, "if_url"]], problems.map { [_1["line"], _1["tag"]] }
  end

  test "settings: what they're for, and only the safe values" do
    Radiant::Config["site.title"] = "Trees"
    Radiant::Config["secret.key"] = "hunter2"
    Radiant::Config.definitions["secret.key"] = Radiant::Config::Definition.new(notes: "A key for something")
    Radiant::Config["hidden.key"] = "hunter3"

    assert_equal "Trees", ask(@connection, :settings_help, key: "site.title")["value"]
    [@connection, @admin].each do |connection|
      secret = ask(connection, :settings_help, key: "secret.key")
      assert_equal "A key for something", secret["about"]
      assert_equal "not shown to assistants", secret["value"]
      assert_match "no help for a setting", refusal(connection, :settings_help, key: "hidden.key")
      refute_match(/hunter/, [ask(connection, :settings_help), ask(connection, :settings_help, words: "key")].to_json)
    end

    RadiantAssistant.add("Trial") { _1.safe_settings "secret.key" }
    assert_equal "hunter2", ask(@admin, :settings_help, key: "secret.key")["value"]
    assert_equal "not shown to assistants", ask(@connection, :settings_help, key: "secret.key")["value"], "safe for administrators"
  ensure
    RadiantAssistant.contributions.delete("Trial")
    Radiant::Config.definitions.delete("secret.key")
  end

  test "the help is searched a section at a time" do
    Dir.mktmpdir do |folder|
      path = File.join(folder, "manual.md")
      File.write(path, "# Trial manual\n\nHello.\n\n## Growing moa\n\nMoa need tussock.\n\n```\n# not a heading\n```\n\n### Feeding\n\nTwice a day.\n")
      RadiantAssistant.add("Trial") { _1.manual "Moa care", path }
      sections = ask(@connection, :search_help, words: "How do I grow moa on tussock?")["sections"]
      assert_equal "Moa care: Trial manual > Growing moa", sections[0]["id"]
      assert_includes sections[0]["text"], "# not a heading"
      assert_equal "Twice a day.", ask(@connection, :search_help, section: "Moa care: Trial manual > Growing moa > Feeding")["text"]
      File.write(path, "# Moa care\n\nMoa are extinct.\n")
      File.utime(Time.now + 5, Time.now + 5, path)
      assert_equal "Moa are extinct.", ask(@connection, :search_help, words: "moa")["sections"][0]["text"], "read again when it changes"
    end
    assert_equal "Tag help: r:children:each", ask(@connection, :search_help, words: "children:each")["sections"][0]["id"]
    assert_match "nothing on that", ask(@connection, :search_help, words: "zxqwv")
    assert_match "Give some words", refusal(@connection, :search_help)
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end

  test "a manual comes before a README, and a short answer before a long mention" do
    Dir.mktmpdir do |folder|
      { "README.md" => "# Birds\n\nWeka eat snails.\n", "manual.md" => "# Birds\n\nWeka eat snails.\n\n# Everything\n\n#{'Other words. ' * 300}Weka and snails.\n" }
        .each { |name, text| File.write(File.join(folder, name), text) }
      RadiantAssistant.add("Trial") { |assistant| %w[README.md manual.md].each { assistant.manual(_1, File.join(folder, _1)) } }
      found = RadiantAssistant::Help.search("Why don't weka eat snails?").map(&:id)
      assert_equal "manual.md: Birds", found[0]
      assert_operator found.index("README.md: Birds"), :<, found.index("manual.md: Everything")
    end
  ensure
    RadiantAssistant.contributions.delete("Trial")
  end

  test "installed extensions' manuals are found by themselves" do
    titles = RadiantAssistant::Help.manuals.map(&:first)
    assert_includes titles, "Reader"
    assert_includes titles, "Snippets"
  end
end
