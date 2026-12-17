require 'test_helper'

class UserAddOnsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'the list defaults to pending and active and pending comes first' do
    sign_in_as_admin

    get user_add_ons_path

    assert_response :success
    assert_select 'tbody tr', count: UserAddOn.holding.count
    assert_select 'tbody tr:first-child', text: /Storage bin/
    assert_select 'a', text: 'Cabinet'
    assert_select 'button', text: 'Approve'
  end

  test 'a member who is not active gets a status dot and a filter' do
    users(:one).update_columns(membership_state: 'inactive_member', active: false,
                               membership_status: 'lapsed', dues_status: 'lapsed')
    sign_in_as_admin

    get user_add_ons_path(membership: 'inactive')

    assert_response :success
    assert_select 'tbody tr', count: users(:one).user_add_ons.holding.count
    assert_select '.status-dot.status-warning'
  end

  test 'csv export follows the filter' do
    sign_in_as_admin

    get export_user_add_ons_path

    assert_response :success
    assert_equal 'text/csv', response.media_type
    assert_includes response.body, 'Example User One'
    assert_not_includes response.body, 'Returned the locker'

    get export_user_add_ons_path(status: 'ended')

    assert_includes response.body, 'Returned the locker'
  end

  test 'staff can assign, approve, and end' do
    sign_in_as_admin
    member = users(:two)

    assert_difference -> { member.user_add_ons.count }, 1 do
      post user_add_ons_path(user_id: member.id), params: {
        user_add_on: { add_on_id: add_ons(:locker).id, identifier: 'C-9' }
      }
    end
    holding = member.user_add_ons.find_by!(identifier: 'C-9')
    assert_predicate holding, :active?
    assert_redirected_to user_path(member)

    pending = user_add_ons(:bin_pending)
    post approve_user_add_on_path(pending)
    assert_predicate pending.reload, :active?

    post release_user_add_on_path(holding)
    assert_predicate holding.reload, :ended?
  end

  test 'staff can assign a priced add-on as complimentary' do
    sign_in_as_admin
    member = users(:two)

    post user_add_ons_path(user_id: member.id), params: {
      user_add_on: { add_on_id: add_ons(:shelf).id, complimentary: '1',
                     membership_plan_id: membership_plans(:supplementary_storage).id }
    }

    holding = member.user_add_ons.order(:id).last
    assert_redirected_to user_path(member)
    assert_predicate holding, :complimentary?
    assert_nil holding.membership_plan_id
    assert_predicate holding, :payment_not_tracked?
  end

  test 'a plain member cannot see every add-on' do
    sign_in_as_plain_member

    get user_add_ons_path

    assert_response :redirect
  end

  test 'an administrator impersonating a plain member cannot assign add-ons' do
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get user_add_ons_path

    assert_response :redirect
  end

  test 'impersonating a member who can assign reaches the list' do
    grant_privileges(users(:one), 'add_ons.assign')
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get user_add_ons_path

    assert_response :success
  end

  test 'the list shows free for a complimentary holding and a free add-on' do
    user_add_ons(:locker_active).update!(complimentary: true)
    add_ons(:storage_bin).update!(cost_mode: 'free')
    sign_in_as_admin

    get user_add_ons_path

    assert_response :success
    assert_select 'td', text: 'Free', minimum: 2
  end

  test 'the assign form offers complimentary for an add-on with no payment plan' do
    sign_in_as_admin

    get new_user_add_on_path(user_id: users(:two).id, add_on_id: add_ons(:locker).id)

    assert_response :success
    assert_select 'label', text: 'Complimentary'
  end

  test 'the assign form offers complimentary for a priced add-on' do
    sign_in_as_admin

    get new_user_add_on_path(user_id: users(:two).id, add_on_id: add_ons(:shelf).id)

    assert_response :success
    assert_select 'label', text: 'Complimentary'
  end

  test 'editing a holding offers complimentary' do
    sign_in_as_admin

    get edit_user_add_on_path(user_add_ons(:locker_active))

    assert_response :success
    assert_select 'label', text: 'Complimentary'
  end

  test 'staff can still assign a disabled add-on' do
    sign_in_as_admin

    get new_user_add_on_path(user_id: users(:one).id)

    assert_select '.action-card-title', text: 'Cabinet'
    assert_select '.action-card-desc', text: 'Storage · TBD'
  end

  test 'the member profile shows the add-ons card to staff' do
    sign_in_as_admin

    get user_path(users(:two))

    assert_response :success
    assert_select 'a', text: 'Assign'
    assert_includes response.body, 'Cabinet'
  end
end
