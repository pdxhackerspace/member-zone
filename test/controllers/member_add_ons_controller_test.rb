require 'test_helper'

class MemberAddOnsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'a member adds a visible add-on and can end it' do
    member = sign_in_as_plain_member

    get new_member_add_on_path
    assert_response :success
    assert_select '.action-card-title', text: 'Locker'
    assert_select '.action-card-title', text: 'Cabinet', count: 0

    get new_member_add_on_path(add_on_id: add_ons(:locker).id)
    assert_response :success
    assert_select 'label', text: 'Locker number'
    assert_select 'label', text: 'Complimentary', count: 0
    assert_select 'div', text: 'TBD'

    get new_member_add_on_path(add_on_id: add_ons(:shelf).id)
    assert_response :success
    assert_select 'label', text: 'Complimentary', count: 0

    assert_difference -> { member.user_add_ons.count }, 1 do
      post member_add_ons_path, params: {
        user_add_on: { add_on_id: add_ons(:locker).id, identifier: 'Z-1' }
      }
    end
    holding = member.user_add_ons.find_by!(identifier: 'Z-1')
    assert_redirected_to member_add_on_path(holding)
    follow_redirect!
    assert_select '.status-headline', text: /Locker is on your account/

    post release_member_add_on_path(holding)
    assert_redirected_to user_path(member)
    assert_predicate holding.reload, :ended?
  end

  test 'a request that needs approval says it is waiting' do
    member = sign_in_as_plain_member

    post member_add_ons_path, params: {
      user_add_on: { add_on_id: add_ons(:storage_bin).id, identifier: '40' }
    }
    holding = member.user_add_ons.order(:id).last

    assert_predicate holding, :pending?
    follow_redirect!
    assert_select '.status-headline', text: 'Waiting for approval'

    post release_member_add_on_path(holding)
    assert_equal 'Request cancelled.', flash[:notice]
  end

  test 'a member cannot read or end another member add-on' do
    sign_in_as_plain_member
    other = user_add_ons(:locker_active)

    get member_add_on_path(other)
    assert_response :not_found

    assert_no_changes -> { other.reload.status } do
      post release_member_add_on_path(other)
    end
    assert_response :not_found
  end

  test 'a hidden add-on cannot be requested' do
    sign_in_as_plain_member

    post member_add_ons_path, params: {
      user_add_on: { add_on_id: add_ons(:cabinet).id, add_on_unit_id: add_on_units(:cabinet_two).id }
    }

    assert_response :not_found
  end

  test 'your add-ons appears on your own profile' do
    member = sign_in_as_plain_member

    get user_path(member)

    assert_response :success
    assert_select '.h-section-label', text: 'Your add-ons'
    assert_select 'a', text: 'Assign', count: 0
  end
end
