require 'test_helper'

class AddOnTest < ActiveSupport::TestCase
  test 'an add-on with no plan is TBD until it is marked free or priced' do
    locker = add_ons(:locker)

    assert_predicate locker, :cost_tbd?
    assert_not locker.free?
    assert_equal 'TBD', locker.price_summary
    assert_equal '$25.00 / Monthly', add_ons(:shelf).price_summary

    locker.update!(cost_mode: 'free')

    assert_predicate locker, :free?
    assert_equal 'Free', locker.price_summary
  end

  test 'identifier label is required unless the add-on has no identifier' do
    add_on = AddOn.new(name: 'Hook', category: 'Hook', identifier_mode: 'free_text')

    assert_not add_on.valid?
    assert_includes add_on.errors[:identifier_label], "can't be blank"

    add_on.identifier_mode = 'none'
    assert add_on.valid?
  end

  test 'name is unique' do
    duplicate = AddOn.new(name: 'Locker', category: 'Locker')

    assert_not duplicate.valid?
  end

  test 'only supplementary plans can be payment options' do
    join = AddOnPlan.new(add_on: add_ons(:locker), membership_plan: membership_plans(:monthly_standard))

    assert_not join.valid?
    assert_includes join.errors[:membership_plan], 'must be a supplementary plan'
  end

  test 'a plan can be offered for an add-on only once' do
    AddOnPlan.create!(add_on: add_ons(:locker), membership_plan: membership_plans(:supplementary_storage))
    duplicate = AddOnPlan.new(add_on: add_ons(:locker), membership_plan: membership_plans(:supplementary_storage))

    assert_not duplicate.valid?
  end

  test 'assigning a primary plan through the catalog is rejected' do
    add_on = add_ons(:locker)
    add_on.membership_plan_ids = [membership_plans(:monthly_standard).id]

    assert_not add_on.valid?
    assert_includes add_on.errors[:membership_plans], 'must be supplementary plans'
  end

  test 'identifier mode cannot change while someone holds the add-on' do
    add_on = add_ons(:locker)
    add_on.identifier_mode = 'none'

    assert_not add_on.valid?
    assert_includes add_on.errors[:identifier_mode], 'cannot change while members hold this add-on'
  end

  test 'a unit label cannot repeat in another case' do
    AddOnUnit.create!(add_on: add_ons(:cabinet), label: 'A-1')
    duplicate = AddOnUnit.new(add_on: add_ons(:cabinet), label: 'a-1')

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:label], 'has already been taken'
  end

  test 'available units omit ones already held and inactive ones' do
    labels = add_ons(:cabinet).available_units.map(&:label)

    assert_equal ['2'], labels
  end
end
