require "rake/testtask"

# This one sets up Doorkeeper before the site starts, so it needs a run of its own.
ALONE = "test/other_doorkeeper_test.rb".freeze

Rake::TestTask.new(:test_together) do |t|
  t.libs << "test" << "lib"
  t.test_files = FileList["test/**/*_test.rb"].exclude(ALONE)
  t.warning = false
end

Rake::TestTask.new(:test_alone) do |t|
  t.libs << "test" << "lib"
  t.test_files = [ALONE]
  t.warning = false
end

task test: %i[test_together test_alone]
task default: :test
