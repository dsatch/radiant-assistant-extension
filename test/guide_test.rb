require_relative "test_helper"

# The guide's tags are the ones people will paste into their sites, so each
# is checked, and the recipes are run.
class GuideTest < ActionDispatch::IntegrationTest
  FILES = Dir[File.expand_path("../guide/[0-9]*.md", __dir__)].sort
  # Tags the guide names from extensions that aren't loaded in these tests.
  ELSEWHERE = %w[stylesheet javascript nav cache mailer hello].freeze

  setup do
    host! "www.example.nz"
    { "site.title" => "Kauri Club", "site.host" => "www.example.nz", "local.timezone" => "UTC", "defaults.page.child_order" => "position" }
      .each { |key, value| Radiant::Config[key] = value }
    @layout = Layout.create!(name: "Bare", content: "<r:content />")
    @home = page("Home", layout: @layout, body: "home")
    @about = page("About us", slug: "about", parent: @home, body: "about", sidebar: "Ring us")
    @contact = page("Contact", parent: @about, body: "contact")
    @news = page("News", parent: @home, body: "news")
    @old = page("Old & new", slug: "old", parent: @news, body: "<b>1</b>", published_at: Time.utc(2026, 11, 3, 9))
    @new = page("Latest", parent: @news, body: "two", published_at: Time.utc(2026, 12, 5, 9))
    page("Draft", parent: @home, status: 1)
    page("Secret", parent: @home, status: 101)
  end

  def examples(heading)
    text = RadiantAssistant::Help.find(heading)&.text or flunk "no section called #{heading}"
    text.scan(/^```\w*\n(.*?)^```/m).flatten
  end

  def shown(content, on: @home)
    on.part(:body).update!(content: content)
    get on.path
    assert_response :success
    response.body.squish.gsub(/>\s+</, "><")
  end

  test "every example is written properly, with tags Radiant has" do
    fences = FILES.flat_map { |file| File.read(file).scan(/^```html\n(.*?)^```/m).flatten }
    assert_operator fences.size, :>=, 20
    fences.each do |fence|
      problems = RadiantAssistant::TagCheck.problems(fence).reject { _1.message.start_with?("There's no snippet called") }
      assert_empty problems, fence
    end
  end

  test "every tag named in the text exists" do
    named = FILES.flat_map { |file| File.read(file).scan(/<r:([\w:]+)|`r:([\w:]+)`/) }.flatten.compact.uniq
    known = [Page, FileNotFoundPage].flat_map(&:tags).uniq
    parts = known.flat_map { _1.split(":") }.uniq
    missing = named.reject { |name| ELSEWHERE.include?(name.split(":").first) || known.include?(name) || (!name.include?(":") && parts.include?(name)) }
    assert_empty missing
  end

  test "every section can be read whole, asked for by name, and has words to find it by" do
    sections = RadiantAssistant::Help.sections.select { _1.source == "Radiant guide" }
    assert_equal sections.size, sections.map { _1.heading.split(" > ").last.downcase }.uniq.size
    sections.each do |section|
      assert_operator section.text.length, :<=, 2500, "#{section.heading} would be cut short in a search"
      assert_not_empty section.also, section.heading
      assert_no_match(/<!-- also/, section.text)
    end
    summary = ask(connect(user), :describe_site)
    assert_equal sections.map { _1.heading.split(" > ").last }, summary["guide_sections"]
    assert_match "Add Child", ask(connect(user("dana")), :search_help, section: "adding a page")["text"]
  end

  test "sections the text points to are there" do
    names = RadiantAssistant::Help.guide_headings
    pointed = FILES.flat_map { |file| File.read(file).scan(/(?:[Ss]ee|as in) "([^"]+)"/) }.flatten.map { _1.delete_suffix(".") }
    assert_not_empty pointed
    pointed.each { |name| assert names.any? { _1.start_with?(name) }, name }
  end

  test "the briefing is short enough for programs that cut long ones off" do
    assert_operator File.size(File.expand_path("../guide/briefing.md", __dir__)), :<, 2000
  end

  test "menus" do
    assert_equal '<ul><li class="here"><a href="/about/">About us</a></li><li><a href="/news/">News</a></li></ul>', shown(examples("A menu of the top pages")[0], on: @contact)
    levels = shown(examples("A menu with two levels (drop-down)")[0])
    assert_includes levels, '<li><a href="/about/">About us</a><ul><li><a href="/about/contact/">Contact</a></li></ul></li>'
    @news.fields.create!(name: "no menu", content: "yes")
    assert_equal '<li><a href="/about/">About us</a></li>', shown(examples("Leaving a page out of a menu")[0])
    assert_equal '<ul><li><a href="/about/">About us</a></li><li><strong>News</strong></li></ul>', shown(examples("A menu of the pages in this section")[0], on: @news)
    chosen = shown(examples("A menu with links you choose yourself")[0], on: @news)
    assert_equal '<a href="/">Home</a> | <strong>News</strong> | <a href="/contact/">Contact</a>', chosen
  end

  test "lists of news" do
    list = shown(examples("The latest news: listing the newest pages of a section")[0])
    assert_equal '<ul><li><a href="/news/latest/">Latest</a><small>5 December 2026</small></li><li><a href="/news/old/">Old & new</a><small>3 November 2026</small></li></ul>', list
    months = shown(examples("Grouping a list by month or year")[0], on: @news)
    assert_equal ["December 2026", "November 2026"], months.scan(%r{<h2>(.*?)</h2>}).flatten
    split = shown(examples("Splitting a long list over several pages")[0].sub('"10"', '"1"'), on: @news)
    assert_equal ["/news/latest/"], split.scan(%r{<h2><a href="(.*?)"}).flatten
    assert_match(/href="[^"]*page=2/, split)
    follow = examples("Links to the next and previous page")[0]
    assert_equal '<a href="/news/latest/">Next: Latest</a>', shown(follow, on: @old)
    assert_equal '<a href="/news/old/">Previous: Old & new</a>', shown(follow, on: @new)
  end

  test "breadcrumbs, links and dates" do
    assert_equal '<a href="/">Home</a> / <a href="/about/">About us</a> / Contact', shown(examples("Breadcrumbs: showing where a page is in the site")[0], on: @contact)
    assert_equal '<a href="/about/">About us</a>', shown(examples("Linking to another page")[0])
    travel_to Time.utc(2027, 1, 6) do
      @new.update!(published_at: Time.utc(2027, 1, 5))
      assert_equal "Tuesday, January 05, 2027", shown("<r:date />", on: @new)
      assert_equal "5 January 2027 06/01/2027 2027", shown(examples("Showing a date, and changing how it looks")[0], on: @new)
    end
  end

  test "an FAQ page, the feed and both sitemaps" do
    faq = shown(examples("A page of questions and answers (FAQ)")[0], on: @news)
    assert_includes faq, '<li><a href="#latest">Latest</a></li>'
    assert_includes faq, '<h2 id="latest">Latest</h2> two'

    @layout.update!(content: examples("An RSS feed of the news")[0], content_type: "application/rss+xml")
    get "/news"
    assert_match "application/rss+xml", response.headers["Content-Type"]
    feed = Nokogiri::XML(response.body, &:strict)
    assert_equal ["Latest", "Old & new"], feed.xpath("//item/title").map(&:text)
    assert_equal "<b>1</b>", feed.xpath("//item/description").last.text
    assert_equal "Sat, 05 Dec 2026 09:00:00 +0000", feed.at_xpath("//item/pubDate").text
    assert_equal "https://www.example.nz/news/latest/", feed.at_xpath("//item/link").text

    visitors, engines = examples("A sitemap page")
    @layout.update!(content: engines, content_type: "application/xml")
    get "/"
    map = Nokogiri::XML(response.body, &:strict).remove_namespaces!
    assert_equal %w[/ /about/ /about/contact/ /news/ /news/old/ /news/latest/], map.xpath("//loc").map { _1.text.delete_prefix("https://www.example.nz") }
    @layout.update!(content: "<r:content />", content_type: "")
    assert_includes shown(visitors), 'href="/news/old/"'
  end

  test "layouts, inherited sidebars and tags for some pages" do
    @layout.update!(content: examples("Making a layout")[0])
    get "/about/contact"
    assert_includes response.body, "<title>Contact - Kauri Club</title>"
    assert_includes response.body, "<aside>Ring us</aside>"
    get "/news"
    assert_not_includes response.body, "<aside>"
    @layout.update!(content: examples("Showing something only on the home page, or only in one section")[0])
    { "/" => ["Only on the home page"], "/news" => ["On every other page"], "/about/contact" => ["On every other page", "On About and every page below it"] }.each do |path, wanted|
      get path
      assert_equal wanted, response.body.lines.map { _1.gsub(/<.*?>/, "").strip }.reject(&:empty?), path
    end
  end

  test "what each status does" do
    page("Under draft", slug: "under", parent: Page.find_by!(slug: "draft"), body: "still here")
    { "/draft" => 404, "/secret" => 404, "/draft/under" => 200, "/About" => 404 }.each { |path, status| get path; assert_equal status, response.status, path }
  end

  test "scheduled pages appear once the home page is opened" do
    later = page("Later", parent: @home, published_at: 2.days.from_now, body: "later")
    assert_equal "Scheduled", later.status.name
    travel 3.days do
      get "/later"
      assert_response :not_found, "Radiant has changed: update the guide"
      get "/"
      get "/later"
      assert_response :success
    end
  end

  test "a new page can be scheduled" do
    post "/admin/login", params: { username_or_email: user("dana").login, password: AssistantTests::PASSWORD }
    get "/admin/pages/#{@home.id}/children/new"
    assert_select "input[name='page[published_at]']"
    post "/admin/pages", params: { page: { title: "Soon", slug: "soon", breadcrumb: "Soon", parent_id: @home.id, status_id: "100", published_at: 3.days.from_now.strftime("%B %-d, %Y") } }
    assert_equal "Scheduled", Page.find_by!(slug: "soon").status.name
  end

  # Faults in Radiant that the guide works around. When one of these fails,
  # Radiant has been fixed, and the guide should change.
  test "what doesn't work in Radiant yet" do
    dana = user("dana")
    post "/admin/login", params: { username_or_email: user("admin", admin: true).login, password: AssistantTests::PASSWORD }
    put "/admin/users/#{dana.id}", params: { user: { designer: "1" } }
    assert_not dana.reload.designer, "guide: Making somebody a designer, or taking it away"
    assert_not CGI.respond_to?(:rfc1123_date), "guide: An RSS feed of the news" if RUBY_VERSION >= "4"
    administrator = User.find_by!(login: "admin")
    put "/admin/users/#{administrator.id}", params: { user: { admin: "0" } }
    assert_not administrator.reload.admin, "guide: Making somebody a designer, or taking it away"
    get "/admin/pages/#{@about.id}/edit"
    assert_not_includes response.body, "removeCurrent", "guide: Removing a part from a page"
    get "/admin/logout"
    post "/admin/login", params: { username_or_email: "dana", password: AssistantTests::PASSWORD, remember_me: "1" }
    assert_no_match(/expires=/i, Array(response.headers["Set-Cookie"]).join, "guide: Being signed out often")
  end
end
