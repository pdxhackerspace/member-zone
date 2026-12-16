# The no-login page a parking email links to. The token reaches exactly one member's
# place on one notice and never signs anybody in. Opening the page does not clear anything:
# mail scanners follow links, so the clear happens on the button.
class ParkingClearancesController < ApplicationController
  rate_limit to: 30, within: 1.minute, name: 'parking-clearance', store: RateLimiting.store,
             with: -> { head :too_many_requests }

  before_action :set_clearance_privacy
  before_action :set_membership

  def show; end

  def create
    redirect_to parking_clearance_path(token: params[:token]), **clearance_flash
  end

  private

  def clearance_flash
    return { notice: "This #{@notice.notice_type} is already cleared." } if @notice.cleared?
    return clear_notice if @notice.clearable_by?(@member)

    request_clearance
  end

  def clear_notice
    result = ParkingNotices::Clear.call(notice: @notice, actor: @member)
    return { notice: "Parking #{@notice.notice_type} cleared." } if result.success?
    return { notice: "This #{@notice.notice_type} is already cleared." } if result.error == :already_cleared

    { alert: 'This parking notice could not be cleared.' }
  end

  def request_clearance
    result = ParkingNotices::RequestClearance.call(notice: @notice, actor: @member)
    case result.error
    when nil then { notice: 'Clearance requested. A staff member will take a look.' }
    when :already_requested then { notice: 'Clearance has already been requested.' }
    else { alert: 'This parking notice does not need a clearance request.' }
    end
  end

  # The token is in the URL. Don't hand it to search engines or to the next site via Referer.
  def set_clearance_privacy
    response.headers['Referrer-Policy'] = 'no-referrer'
  end

  # Unknown and expired tokens get the same page, so a guessed token learns nothing.
  # A member who can no longer sign in cannot clear from here either.
  def set_membership
    @membership = membership_from_token
    member = @membership&.user
    if @membership.nil? || member.nil? || member.terminal_membership_state?
      render :expired, status: :not_found
      return
    end

    @notice = @membership.parking_notice
    @member = member
  end

  def membership_from_token
    token = params[:token]
    ParkingNoticeMember.find_by_token_for(:email_clearance, token) ||
      ParkingNoticeMember.find_by_token_for(:arrival_clearance, token)
  end
end
