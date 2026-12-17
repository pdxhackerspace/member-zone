require 'test_helper'

class AddOnsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'an administrator manages the catalog' do
    sign_in_as_admin

    get add_ons_path
    assert_response :success
    assert_select 'a', text: 'Locker'
    assert_select '.badge', text: 'Disabled'
    assert_select 'td', text: 'TBD'

    assert_difference -> { AddOn.count }, 1 do
      post add_ons_path, params: { add_on: catalog_params }
    end
    add_on = AddOn.find_by!(name: 'Cage')
    assert_redirected_to edit_add_on_path(add_on)
    assert_equal membership_plans(:supplementary_storage), add_on.membership_plans.sole
    assert_not add_on.free?

    patch add_on_path(add_on), params: { add_on: { name: 'Shop cage', membership_plan_ids: [''] } }
    assert_redirected_to edit_add_on_path(add_on)
    assert_predicate add_on.reload, :cost_tbd?
    assert_equal 'TBD', add_on.price_summary

    patch add_on_path(add_on), params: { add_on: { cost_mode: 'free', visible: '0' } }
    assert_predicate add_on.reload, :free?
    assert_not add_on.visible?

    assert_difference -> { AddOnUnit.count }, 3 do
      post add_on_units_path(add_on), params: { labels: '1-3' }
    end
    assert_redirected_to edit_add_on_path(add_on)

    unit = add_on.add_on_units.find_by!(label: '2')
    patch add_on_unit_path(add_on, unit), params: { add_on_unit: { active: '0' } }
    assert_not unit.reload.active?

    assert_difference -> { AddOn.count }, -1 do
      delete add_on_path(add_on)
    end
    assert_redirected_to add_ons_path
  end

  test 'a catalog add-on can name the groups that get it free' do
    sign_in_as_admin
    group = application_groups(:sample_group)

    get add_ons_path
    assert_select 'label', text: 'Sample Group · Sample Application'

    patch add_on_path(add_ons(:locker)), params: {
      add_on: { complimentary_group_ids: ['', group.id] }
    }

    assert_equal [group], add_ons(:locker).reload.complimentary_groups
  end

  test 'a held add-on cannot be deleted' do
    sign_in_as_admin

    assert_no_difference -> { AddOn.count } do
      delete add_on_path(add_ons(:locker))
    end
    assert_redirected_to edit_add_on_path(add_ons(:locker))
  end

  test 'a plain member cannot open the catalog' do
    sign_in_as_plain_member

    get add_ons_path

    assert_response :redirect
  end

  test 'an administrator impersonating a plain member cannot open the catalog' do
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get add_ons_path

    assert_response :redirect
  end

  test 'impersonating a member who holds the privilege can open the catalog' do
    grant_privileges(users(:one), 'add_ons.manage')
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get add_ons_path

    assert_response :success
  end

  test 'a member granted the privilege can open the catalog' do
    member = sign_in_as_plain_member
    grant_privileges(member, 'add_ons.manage')
    sign_in_as_plain_member

    get add_ons_path

    assert_response :success
  end

  private

  def catalog_params
    {
      name: 'Cage',
      category: 'Storage',
      description: 'A lockable cage',
      approval_mode: 'requires_approval',
      identifier_mode: 'inventory',
      identifier_label: 'Cage',
      visible: '1',
      display_order: '2',
      membership_plan_ids: ['', membership_plans(:supplementary_storage).id]
    }
  end
end
