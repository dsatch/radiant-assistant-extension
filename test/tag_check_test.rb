require_relative "test_helper"

class TagCheckTest < ActiveSupport::TestCase
  def check(text, **options) = RadiantAssistant::TagCheck.problems(text, **options).map { [_1.line, _1.tag, _1.message] }

  test "tags that are right" do
    ["", "Just <b>text</b> about r:title", "<r:title />", "<r:children:each><r:title /></r:children:each>",
     "<r:children><r:each order='asc'><r:link /></r:each></r:children>", "<r:children:first><r:content part=\"body\"/></r:children:first>",
     "<r:find url=\"/\"><r:children:count /></r:find>"].each { |text| assert_equal [], check(text), text }
  end

  # Whatever this says about a name, a page using the tag has to agree.
  test "every tag that exists is known" do
    names = RadiantAssistant::TagCheck::Names.new(Page.tags)
    Page.tags.each { |name| assert names.known?(name, inside: []), name }
  end

  test "tags that aren't here" do
    assert_equal [[2, "gallery", "There's no <r:gallery> tag here."]], check("One\n<r:gallery />")
    assert_equal ["children:every"], check("<r:children:every><r:title /></r:children:every>").map { _1[1] }
  end

  test "tags not closed, or closed in the wrong order" do
    assert_match(/never closed/, check("a\nb <r:title>")[0][2])
    assert_match(/isn't open/, check("</r:children>")[0][2])
    problems = check("<r:children>\n<r:each>\n</r:children>")
    assert_equal [[2, "each"]], problems.map { _1.first(2) }
    assert_match(/before <\/r:children> on line 3/, problems[0][2])
  end

  test "tags that aren't finished" do
    assert_equal [[2, "title"]], check("x\n<r:title").map { _1.first(2) }
    assert_equal [[1, "find"]], check("<r:find url=\"/>").map { _1.first(2) }
  end

  test "snippets that aren't here" do
    Snippet.create!(name: "footer")
    assert_equal [], check('<r:snippet name="footer" />')
    assert_match "no snippet called header", check('<r:snippet name="header" />')[0][2]
  end

  test "lines are right after repeated text" do
    assert_equal [[4, "nope"]], check("<r:title />\n<r:title />\n<r:title />\n<r:nope />").map { _1.first(2) }
  end

  test "a page type's own tags, and very long text" do
    type = Class.new(Page) { def self.name = "MoaPage" }
    type.class_eval { tag("moa") { "" } }
    assert_equal [], check("<r:moa />", page_type: type)
    assert_equal 1, check("<r:moa />").size
    assert_match(/too long/, check("<r:title />" * 10_000)[0][2])
    slow = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    check("<r:title a=\"" * 8000)
    check("<r:a>" * 5000)
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - slow, :<, 10
  end
end
