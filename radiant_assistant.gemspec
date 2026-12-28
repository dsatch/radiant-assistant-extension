require_relative "lib/radiant_assistant/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_assistant"
  spec.version     = RadiantAssistant::VERSION
  spec.authors     = [ "Dean Satchell" ]
  spec.homepage    = "https://github.com/dsatch/radiant-assistant-extension"
  spec.summary     = "Lets an AI assistant look things up on a Radiant CMS site"
  spec.description = "Radiant CMS extension that lets people with an admin login connect their own AI assistant to the site, to look things up and answer questions. It can't change anything."
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.add_dependency "radiant"
  spec.add_dependency "mcp", "~> 1.15"
  spec.add_dependency "doorkeeper", "~> 6.0"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,guide}/**/*", "lib/**/*", "README.md", "LICENSE"]
  end
end
