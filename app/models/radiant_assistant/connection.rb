module RadiantAssistant
  # One AI program connected by one person with an admin login, either by
  # signing in (see SignIn) or with a key they copied. Only a digest of the key
  # is kept. It ends when it's removed, when the person's login is, when their
  # password changes, and when it hasn't been used for 90 days.
  class Connection < ActiveRecord::Base
    self.table_name = "radiant_assistant_connections"
    UNUSED = 90.days

    belongs_to :user, class_name: "::User"

    validates :name, presence: true, length: { maximum: 60 }

    # Whatever it had been given goes too.
    after_destroy { SignIn.forget(user_id, app_address) if signed_in? }

    # Only just after it's made.
    attr_reader :token

    class << self
      def start(user:, name:, can_suggest: false)
        token = "radiant_#{SecureRandom.urlsafe_base64(32)}"
        new(user: user, name: name.to_s.squish, can_suggest: can_suggest, token_digest: digest(token), password_stamp: stamp(user)).tap do |connection|
          connection.instance_variable_set(:@token, token) if connection.save
        end
      end

      # Somebody has approved an app. Approving it again carries on with the
      # connection it has, but whether it may suggest is what they've just said.
      def signed_in(user:, app:, can_suggest: false)
        find_or_initialize_by(user_id: user.id, app_address: app.uid).tap do |connection|
          connection.update!(name: SignIn::App.title(app), can_suggest: can_suggest, password_stamp: stamp(user), updated_at: Time.current)
        end
      end

      # The connection with this key or pass, if it hasn't ended.
      def for_token(token, site = nil)
        return if token.blank?

        connection = find_by(token_digest: digest(token)) || SignIn.connection_for(token, site) or return
        connection.ended? ? connection.destroy && nil : connection
      end

      # The ones that still work. Those that have ended are cleared away.
      def current
        ended, working = includes(:user).order(:created_at, :id).partition(&:ended?)
        ended.each(&:destroy)
        working
      end

      def clear_ended = current

      def digest(token) = Digest::SHA256.hexdigest(token)
      # Different after a new password, however it was changed.
      def stamp(user) = Digest::SHA256.hexdigest("#{user.id}:#{user.password_digest}")
    end

    def signed_in? = app_address.present?

    def ended?
      user.nil? || [last_used_at, updated_at].compact.max < UNUSED.ago ||
        !ActiveSupport::SecurityUtils.secure_compare(password_stamp, self.class.stamp(user))
    end

    # Its lookups stay on record until they're 30 days old.
    def used!
      update_columns(last_used_at: Time.current) if last_used_at.nil? || last_used_at < 1.minute.ago
    end
  end
end
