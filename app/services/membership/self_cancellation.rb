module Membership
  # A member telling us they cancelled, from Manage membership or from a past-due reminder.
  # It records the cancellation and nothing about their payments: the next charge brings
  # them back, the same as a cancellation we heard about from a provider.
  class SelfCancellation
    SOURCES = %w[profile email_link].freeze

    # inactive_member is included so a reminder link still works after the nightly tick has
    # already lapsed them: nothing moves, but the stamp stops the lapse mail.
    ELIGIBLE_STATES = %w[
      new_member provisional_member current_member overdue_member inactive_member
    ].freeze

    Result = Data.define(:status, :user) do
      def applied? = status.in?(%i[cancelled noted])
      def already_recorded? = status == :already_recorded
      def ineligible? = status == :ineligible
    end

    def self.call(user, source:)
      new(user, source).call
    end

    # Whether the member can mark themselves cancelled. inactive_member is included so a
    # reminder link still works after the nightly tick has already lapsed them: nothing
    # moves, but the stamp stops the lapse mail treating them as someone who stopped paying.
    def self.eligible?(user)
      return false if user.service_account?
      return false if user.cancellation_recorded?
      return false if user.membership_state.in?(MembershipPayments::CANCELLATION_LOCKED_STATES)

      user.effective_membership_state.in?(ELIGIBLE_STATES)
    end

    def initialize(user, source)
      @user = user
      @source = source
    end

    def call
      return result(:ineligible) unless SOURCES.include?(@source)

      skip_landing_email = false
      previous_skip = Current.skip_membership_state_email
      begin
        @user.with_lock do
          @user.reload
          if @user.cancellation_recorded? || @user.cancelled_member?
            WithdrawOverdueReminders.call(@user)
            return result(:already_recorded)
          end
          return result(:ineligible) unless @user.self_cancellable?

          from_state = @user.membership_state
          skip_landing_email = @user.cancellation_landing_state == 'inactive_member'
          Current.skip_membership_state_email = true if skip_landing_email

          status = @user.settle_cancellation!(Time.current)
          return result(:ineligible) unless status.in?(%i[cancelled noted])

          write_journal(from_state)
          WithdrawOverdueReminders.call(@user)
          result(status)
        end
      ensure
        Current.skip_membership_state_email = previous_skip if skip_landing_email
      end
    end

    private

    def result(status)
      Result.new(status: status, user: @user)
    end

    def write_journal(from_state)
      without_impersonation_note do
        Journal.create!(
          user: @user,
          actor_user: actor,
          action: 'membership_self_cancelled',
          highlight: true,
          changed_at: Time.current,
          changes_json: {
            'membership_self_cancelled' => {
              'source' => @source,
              'previous_membership_state' => from_state,
              'new_membership_state' => @user.membership_state
            }
          }
        )
      end
    end

    # The profile button acts as whoever is signed in, so an administrator impersonating a
    # member is named as the actor. The email link is the member's own act even when the
    # browser happens to be signed in as someone else.
    def actor
      return @user unless @source == 'profile'

      Current.actor || @user
    end

    def without_impersonation_note
      saved_true_user = nil
      if @source == 'email_link' && Current.acting_as
        saved_true_user = Current.true_user
        Current.true_user = Current.user
      end
      yield
    ensure
      Current.true_user = saved_true_user if saved_true_user
    end
  end
end
