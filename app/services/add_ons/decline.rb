module AddOns
  class Decline
    def self.call(user_add_on, by:)
      new(user_add_on, by).call
    end

    def initialize(user_add_on, by)
      @user_add_on = user_add_on
      @by = by
    end

    def call
      unless @user_add_on.pending?
        @user_add_on.errors.add(:status, 'can only be declined while pending')
        return @user_add_on
      end

      @user_add_on.update!(status: 'declined', approved_by: @by)
      Notifier.declined(@user_add_on)
      @user_add_on
    end
  end
end
