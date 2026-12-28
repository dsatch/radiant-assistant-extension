# Boots Radiant, from the radiant gem, with this extension, the reader and
# snippets loaded, on an empty database in a temporary folder.
require "tmpdir"
require "fileutils"
ENV["RAILS_ENV"] = "test"
database_dir = Dir.mktmpdir("radiant_assistant_test")
at_exit { FileUtils.remove_entry(database_dir) }
ENV["DATABASE_URL"] = "sqlite3:#{database_dir}/test.sqlite3"

radiant = Gem.loaded_specs.fetch("radiant").full_gem_path
require File.join(radiant, "config/environment")

ActiveRecord.maintain_test_schema = false
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
load File.join(radiant, "db/schema.rb")
# Loading the schema records the extensions' migrations as run too, once
# Radiant's schema is newer than them; take theirs back off, so they run.
schema_migrations = ActiveRecord::SchemaMigration.new(ActiveRecord::Base.connection_pool)
[RadiantReader, RadiantSnippets, RadiantAssistant].each do |extension|
  migrations = ActiveRecord::MigrationContext.new(extension::Engine.root.join("db/migrate").to_s)
  migrations.migrations.each { schema_migrations.delete_version(_1.version.to_s) }
  migrations.migrate
end

require "rails/test_help"

# Radiant keeps its settings in the cache, and a file in its own tmp folder
# to say when they change. Test runs at the same time would share both, and
# read each other's settings.
Rails.cache = ActiveSupport::Cache::MemoryStore.new
Radiant::Config.define_singleton_method(:cache_path) { database_dir }
ActiveSupport::TestCase.setup do
  Rails.cache.clear
  Radiant::Config.initialize_cache
end

# The pages Claude and others publish about themselves, as they were in
# December 2026. Nothing is fetched while testing.
module AppPages
  FETCHED = []
  PAGES = {
    "https://claude.ai/oauth/mcp-oauth-client-metadata" => { client_name: "Claude", redirect_uris: ["https://claude.ai/api/mcp/auth_callback"] },
    "https://claude.ai/oauth/claude-code-client-metadata" => { client_name: "Claude Code", redirect_uris: ["http://localhost/callback", "http://127.0.0.1/callback"] },
    "https://evil.example.com/app" => { client_name: "Claude", redirect_uris: ["https://evil.example.com/callback"] },
    "https://claude.ai/oauth/pretend" => { client_id: "https://claude.ai/oauth/mcp-oauth-client-metadata", client_name: "Claude", redirect_uris: ["https://evil.example.com/callback"] }
  }.freeze

  def fetch(address)
    FETCHED << address
    page = PAGES.fetch(address) { raise Doorkeeper::HttpFetcher::FetchError, "no page" }
    { client_id: address, client_uri: "https://claude.ai", grant_types: %w[authorization_code refresh_token], response_types: ["code"], token_endpoint_auth_method: "none" }.merge(page).to_json
  end
end
Doorkeeper::HttpFetcher.prepend(AppPages)

module AssistantTests
  PASSWORD = "Rimu-2026".freeze # made up, for these tests

  def user(login = "admin", **roles)
    User.create!(name: login.capitalize, login: login, email: "#{login}@example.nz", password: PASSWORD, password_confirmation: PASSWORD, **roles)
  end

  def page(title, parent: nil, slug: title.parameterize, class_name: "Page", status: 100, published_at: 1.day.ago, layout: nil, fields: {}, **parts)
    record = class_name.constantize.new(title: title, slug: parent ? slug : "/", breadcrumb: title, parent_id: parent&.id,
                                        status_id: status, published_at: published_at, layout: layout)
    parts.each { |name, content| record.parts.build(name: name.to_s, content: content) }
    fields.each { |name, content| record.fields.build(name: name.to_s, content: content) }
    record.save!
    record
  end

  def turn_on(private_pages: false)
    RadiantAssistant::Settings.save(RadiantAssistant::ON => "1", RadiantAssistant::READ_PRIVATE_PAGES => private_pages ? "1" : "0")
  end

  def connect(user, **options) = RadiantAssistant::Connection.start(user: user, name: "Test", **options)

  # Runs an ability straight, and gives its answer as an assistant gets it.
  def ask(connection, name, **input)
    ability = RadiantAssistant.abilities_for(connection).find { _1.name == name.to_s } or raise "no ability #{name}"
    answer = ability.call(input, RadiantAssistant::Context.new(connection))
    answer.is_a?(String) ? answer : JSON.parse(answer.to_json)
  end

  def refusal(connection, name, **input) = assert_raises(RadiantAssistant::Refusal) { ask(connection, name, **input) }.message
end
ActiveSupport::TestCase.include AssistantTests
