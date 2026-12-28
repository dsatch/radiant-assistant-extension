source "https://rubygems.org"

gemspec name: "radiant_assistant"

# Radiant on Rails 8, from its rails8 branch. Radiant isn't on rubygems.org as a
# Rails 8 gem yet.
gem "radiant", github: "radiant/radiant", branch: "rails8"
gem "sqlite3", ">= 2.1"

gem "minitest", "~> 5.25"
gem "rake"

# Reading snippets, and leaving out pages limited to groups of readers, are
# tested with these. They're optional.
gem "radiant_snippets", github: "dsatch/radiant-snippets-extension", branch: "rails8"
gem "radiant_reader", github: "dsatch/radiant-reader-extension", branch: "rails8"
gem "radiant_layouts", github: "dsatch/radiant-share-layouts-extension", branch: "rails8"
