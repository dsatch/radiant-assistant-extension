module RadiantAssistant
  # What an assistant is told when it connects.
  module Briefing
    FILE = Engine.root.join("guide/briefing.md")

    def self.text = FILE.read(encoding: "UTF-8")
  end
end
