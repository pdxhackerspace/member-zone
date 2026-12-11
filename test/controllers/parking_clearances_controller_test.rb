require 'test_helper'

class ParkingClearancesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @notice = parking_notices(:active_permit)
    @membership = @notice.parking_notice_members.find_by!(user: users(:one))
    @token = @membership.generate_token_for(:arrival_clearance)
  end

  test 'opening the link shows the notice and does not clear it' do
    get parking_clearance_path(@token)

    assert_response :success
    assert_match 'Clear this permit', response.body
    assert_match @notice.description, response.body
    assert_not @notice.reload.cleared?
  end

  test 'the button clears the notice' do
    post parking_clearance_path(@token)

    assert_redirected_to parking_clearance_path(@token)
    assert @notice.reload.cleared?
    assert_equal users(:one), @notice.cleared_by

    follow_redirect!
    assert_match 'Cleared by you', response.body
  end

  test 'a notice that needs staff clearance requests it instead of clearing' do
    @notice.update!(requires_admin_clearance: true)

    get parking_clearance_path(@token)

    assert_response :success
    assert_match 'Request clearance', response.body
    assert_no_match(/Clear this permit/, response.body)

    post parking_clearance_path(@token)

    assert @notice.reload.clearance_requested?
    assert_not @notice.cleared?
  end

  test 'an unknown token and an expired token show the same page' do
    get parking_clearance_path('not-a-token')

    assert_response :not_found
    assert_match 'no longer works', response.body
    assert_match 'stop working after a while', response.body
    assert_equal 'no-referrer', response.headers['Referrer-Policy']

    travel 8.days do
      get parking_clearance_path(@token)
    end

    assert_response :not_found
    assert_match 'no longer works', response.body
  end

  test 'an email link shows the notice with its expiry time and does not clear it' do
    get parking_clearance_path(email_token)

    assert_response :success
    assert_match 'Clear this permit', response.body
    assert_match expiry_text(@notice), response.body
    assert_match 'noindex', response.body
    assert_not @notice.reload.cleared?
  end

  test 'posting an email link clears once and does not sign anyone in' do
    token = email_token

    post parking_clearance_path(token)

    assert_nil session[:user_id]
    assert_equal users(:one), @notice.reload.cleared_by
    assert_no_difference -> { @notice.events.where(event_type: 'cleared').count } do
      post parking_clearance_path(token)
    end
    follow_redirect!
    assert_match 'Cleared by you', response.body
  end

  test 'posting after the parking tab cleared it says already cleared' do
    with_local_auth { post_after_tab_clear }
  end

  test 'the email link and the parking tab record the same clear' do
    with_local_auth { compare_link_clear_to_tab }
  end

  test 'a signed-in member pressing someone else\'s link clears as the token member' do
    with_local_auth { post_as_someone_else }
  end

  test 'a notice cleared by someone else is described without naming them' do
    staff = users(:two)
    grant_privileges(staff, 'parking.manage_notices')
    ParkingNotices::Clear.call(notice: @notice, actor: staff)

    get parking_clearance_path(@token)

    assert_match 'Cleared by someone else', response.body
    assert_no_match staff.display_name, response.body
    assert_no_match staff.email, response.body
  end

  test 'an email link stops working after 24 hours and clears nothing' do
    token = email_token

    travel 25.hours do
      get parking_clearance_path(token)
    end

    assert_response :not_found
    assert_no_match @notice.description, response.body
    assert_not @notice.reload.cleared?
  end

  test 'a banned member is shown the expired page' do
    @membership.user.update_columns(membership_state: 'banned_member')

    get parking_clearance_path(@token)

    assert_response :not_found
    assert_no_match @notice.description, response.body
    assert_not @notice.reload.cleared?
  end

  private

  def email_token
    @membership.generate_token_for(:email_clearance)
  end

  def expiry_text(notice)
    notice.expires_at.in_time_zone.strftime('%B %-d, %Y at %-l:%M %p %Z')
  end

  def post_after_tab_clear
    member = sign_in_as_plain_member
    notice = permit_for(member)
    patch close_member_parking_permit_path(notice)

    assert_no_difference -> { notice.events.where(event_type: 'cleared').count } do
      post parking_clearance_path(clearance_token(notice, member))
    end
    assert_match 'already cleared', flash[:notice]
  end

  def compare_link_clear_to_tab
    member = sign_in_as_plain_member
    via_link = permit_for(member)
    via_tab = permit_for(member)
    post parking_clearance_path(clearance_token(via_link, member))
    patch close_member_parking_permit_path(via_tab)

    assert_equal clearance_signature(via_tab), clearance_signature(via_link)
  end

  def post_as_someone_else
    other = sign_in_as_plain_member
    post parking_clearance_path(email_token)

    assert_equal users(:one), @notice.reload.cleared_by
    assert_equal other.id, session[:user_id]
    entry = Journal.find_by!(action: 'parking_notice_cleared', user: users(:one))
    assert_equal users(:one), entry.actor_user
  end

  def permit_for(member)
    ParkingNotice.create!(
      notice_type: 'permit', status: 'active', issued_by: member, description: 'Paired clear',
      location: 'Woodshop', expires_at: Time.zone.local(2026, 12, 20, 18, 0, 0), members: [member]
    )
  end

  def clearance_token(notice, member)
    notice.parking_notice_members.find_by!(user: member).generate_token_for(:email_clearance)
  end

  def clearance_signature(notice)
    notice.reload
    event = notice.events.find_by!(event_type: 'cleared')
    {
      status: notice.status,
      cleared_by_id: notice.cleared_by_id,
      event: event.slice('event_type', 'actor_id', 'note', 'api_token_id'),
      journals: clearance_journals(notice)
    }
  end

  def clearance_journals(notice)
    rows = Journal.where(action: 'parking_notice_cleared').filter_map do |entry|
      next unless entry.changes_json.dig('parking_notice', 'id') == notice.id

      payload = entry.changes_json.deep_dup
      payload['parking_notice']['id'] = nil
      { action: entry.action, user_id: entry.user_id, actor_user_id: entry.actor_user_id, payload: payload }
    end
    rows.sort_by { |entry| entry[:user_id] }
  end
end
