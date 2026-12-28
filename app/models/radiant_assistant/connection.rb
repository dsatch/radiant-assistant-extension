module RadiantAssistant
  # One AI program connected by one person with an admin login. It has a token
  # in place of their password, and only a digest of that is kept. It ends when
  # it's removed, when the person's login is, and when their password changes.
  class Connection < ActiveRecord::Base
    self.table_name = "radiant_assistant_connections"

    belongs_to :user, class_name: "::User"

    validates :name, presence: true, length: { maximum: 60 }

    # Only just after it's made.
    attr_reader :token

    class << self
      def start(user:, name:, can_suggest: false)
        token = "radiant_#{SecureRandom.urlsafe_base64(32)}"
        new(user: user, name: name.to_s.squish, can_suggest: can_suggest, token_digest: digest(token), password_stamp: stamp(user)).tap do |connection|
          connection.instance_variable_set(:@token, token) if connection.save
        end
      end

      # The connection with this token, if it hasn't ended.
      def for_token(token)
        return if token.blank?

        connection = find_by(token_digest: digest(token)) or return
        connection.ended? ? connection.destroy && nil : connection
      end

      # The ones that still work. Those that have ended are cleared away.
      def current
        ended, working = includes(:user).order(:created_at, :id).partition(&:ended?)
        ended.each(&:destroy)
        working
      end

      def digest(token) = Digest::SHA256.hexdigest(token)
      # Different after a new password, however it was changed.
      def stamp(user) = Digest::SHA256.hexdigest("#{user.id}:#{user.password_digest}")
    end

    def ended? = user.nil? || !ActiveSupport::SecurityUtils.secure_compare(password_stamp, self.class.stamp(user))

    # Its lookups stay on record until they're 30 days old.
    def used!
      update_columns(last_used_at: Time.current) if last_used_at.nil? || last_used_at < 1.minute.ago
    end
  end
end
