require 'test_helper'

class UserAddOnTest < ActiveSupport::TestCase
  test 'free text requires an identifier and no unit' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:locker), status: 'active')

    assert_not holding.valid?
    assert_includes holding.errors[:identifier], "can't be blank"

    holding.identifier = 'C-1'
    holding.add_on_unit = add_on_units(:cabinet_two)
    assert_not holding.valid?
    assert_includes holding.errors[:add_on_unit], 'must be blank'
  end

  test 'inventory requires a unit of that add-on and no free-text identifier' do
    holding = UserAddOn.new(user: users(:one), add_on: add_ons(:cabinet), status: 'pending', identifier: 'nope')

    assert_not holding.valid?
    assert_includes holding.errors[:add_on_unit], "can't be blank"
    assert_includes holding.errors[:identifier], 'must be blank'
  end

  test 'an inactive unit cannot be newly assigned' do
    holding = UserAddOn.new(user: users(:one), add_on: add_ons(:cabinet), add_on_unit: add_on_units(:cabinet_retired),
                            status: 'pending')

    assert_not holding.valid?
    assert_includes holding.errors[:add_on_unit], 'is not available'
  end

  test 'a unit from another add-on is rejected' do
    holding = UserAddOn.new(user: users(:one), add_on: add_ons(:locker), add_on_unit: add_on_units(:cabinet_two),
                            identifier: 'Z-9', status: 'active')

    assert_not holding.valid?
    assert_includes holding.errors[:add_on_unit], 'must be blank'
  end

  test 'none mode rejects an identifier and a unit' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:shelf), identifier: 'x', status: 'active',
                            membership_plan: membership_plans(:supplementary_storage))

    assert_not holding.valid?
    assert_includes holding.errors[:identifier], 'must be blank'
  end

  test 'a payment option has to be one of the add-on plans' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:shelf), status: 'active')

    assert_not holding.valid?
    assert_includes holding.errors[:membership_plan], 'must be chosen'

    holding.membership_plan = membership_plans(:monthly_standard)
    assert_not holding.valid?
    assert_includes holding.errors[:membership_plan], 'is not a payment option for this add-on'
  end

  test 'a free add-on rejects a plan' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:locker), identifier: 'D-1', status: 'active',
                            membership_plan: membership_plans(:supplementary_storage))

    assert_not holding.valid?
    assert_includes holding.errors[:membership_plan], 'is not a payment option for this add-on'
  end

  test 'display identifier prefers the unit label' do
    assert_equal 'B-12', user_add_ons(:locker_active).display_identifier
    assert_equal '1', user_add_ons(:cabinet_held).display_identifier
    assert_equal 'TBD', user_add_ons(:locker_active).cost_label
    assert_equal '$25.00 / Monthly', user_add_ons(:shelf_active).cost_label
  end

  test 'an identifier already in use is refused regardless of case' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:locker), identifier: 'b-12', status: 'active')

    assert_not holding.valid?
    assert_includes holding.errors[:identifier], 'is already in use'
    assert_raises(ActiveRecord::RecordNotUnique) { holding.save!(validate: false) }
  end

  test 'two open holdings cannot share an identifier' do
    duplicate = user_add_ons(:locker_active).dup
    duplicate.user = users(:two)

    assert_not duplicate.valid?

    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save!(validate: false) }
  end

  test 'an ended holding can reuse an identifier' do
    assert_equal user_add_ons(:locker_active).identifier, user_add_ons(:locker_ended).identifier
    assert user_add_ons(:locker_ended).valid?
  end

  test 'a complimentary holding of a priced add-on needs no plan' do
    holding = UserAddOn.new(user: users(:two), add_on: add_ons(:shelf), status: 'active', complimentary: true,
                            membership_plan: membership_plans(:supplementary_storage))

    assert_predicate holding, :valid?
    assert_nil holding.membership_plan
    assert_equal 'Complimentary', holding.cost_label
  end

  test 'a complimentary holding still keeps its unit exclusive' do
    holding = UserAddOn.new(user: users(:one), add_on: add_ons(:cabinet), add_on_unit: add_on_units(:cabinet_one),
                            status: 'active', complimentary: true)

    assert_not holding.valid?
    assert_includes holding.errors[:add_on_unit_id], 'has already been taken'
  end

  test 'two open holdings cannot share a unit' do
    duplicate = user_add_ons(:cabinet_held).dup
    duplicate.user = users(:one)

    assert_not duplicate.valid?
    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save!(validate: false) }
  end
end
