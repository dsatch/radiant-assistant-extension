module RadiantAssistant
  # Counts by the minute, in the site's cache. A site without one has no limit.
  module Limit
    def self.over?(name, most)
      Rails.cache.increment("radiant_assistant/#{name}/#{Time.current.to_i / 60}", 1, expires_in: 2.minutes).to_i > most
    end
  end
end
