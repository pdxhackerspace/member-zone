# A member marking their own membership cancelled. The email link never signs anyone in,
# and opening it does not cancel anything: mail scanners follow links, so the change
# happens on the button. The signed-in path is the same action from Manage membership,
# and it acts on current_user — the member an administrator is impersonating, when they are.
class MembershipCancellationsController < ApplicationController
  rate_limit to: 30, within: 1.minute, name: 'membership-cancellation', store: RateLimiting.store,
             with: -> { head :too_many_requests }

  before_action :require_authenticated_user!, unless: :token_request?
  before_action :set_member

  def show
    render :expired, status: :not_found if @member.nil?
  end

  def create
    return render(:expired, status: :not_found) if @member.nil?

    result = Membership::SelfCancellation.call(@member, source: source)
    redirect_to return_path, **flash_for(result)
  end

  private

  def token_request?
    params[:token].present?
  end

  def set_member
    @member = if token_request?
                User.find_by_token_for(:membership_cancellation, params[:token])
              else
                current_user
              end
  end

  def source
    token_request? ? 'email_link' : 'profile'
  end

  def return_path
    return membership_cancellation_path(token: params[:token]) if token_request?

    user_path(current_user)
  end

  def flash_for(result)
    case result.status
    when :cancelled, :noted then { notice: applied_notice(result.user.reload) }
    when :already_recorded
      { notice: 'Your cancellation is already recorded. This did not change your payments.' }
    else
      { alert: 'This membership cannot be marked as cancelled from here.' }
    end
  end

  def applied_notice(member)
    base = 'Your membership is marked as cancelled. This did not cancel your payments.'
    ended = 'Your access has ended because the date you paid through has passed.'
    return "#{base} #{ended}" if member.inactive_member?

    through = member.dues_paid_through_at
    return base if through.blank?

    "#{base} You keep access until #{through.to_date.strftime('%b %-d, %Y')}."
  end
end
