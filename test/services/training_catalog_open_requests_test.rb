require 'test_helper'

class TrainingCatalogOpenRequestsTest < ActiveSupport::TestCase
  setup do
    @laser = training_topics(:laser_cutting)
    @wood = training_topics(:woodworking)
    @pending = training_requests(:pending_laser_request)
  end

  test 'admins see every open request and a zero where none are open' do
    view = TrainingCatalogOpenRequests.new(users(:one).tap { |user| user.update!(is_admin: true) })

    assert view.shown?
    assert_equal [@pending], view.requests
    assert_equal 1, view.count_for(@laser)
    assert_equal 0, view.count_for(@wood)
    assert view.attention?(@laser)
    assert_not view.attention?(@wood)
    assert_equal 'fw-medium', view.cell_class(@laser)
    assert_equal 'muted-num', view.cell_class(@wood)
  end

  test 'a trainer sees counts and requests only for topics they train' do
    trainer = users(:two)
    TrainerCapability.create!(user: trainer, training_topic: @wood)
    other = TrainingRequest.create!(
      user: users(:one), training_topic: @wood, share_contact_info: false, status: 'pending'
    )
    view = TrainingCatalogOpenRequests.new(trainer)

    assert view.shown?
    assert_nil view.count_for(@laser)
    assert_not view.attention?(@laser)
    assert_nil view.cell_class(@laser)
    assert_equal 1, view.count_for(@wood)
    assert_equal [other], view.requests
  end

  test 'responded and closed requests are not open' do
    admin = users(:one).tap { |user| user.update!(is_admin: true) }
    @pending.dismiss_for_trainers!
    view = TrainingCatalogOpenRequests.new(admin)

    assert_empty view.requests
    assert_equal 0, view.count_for(@laser)
    assert_equal 0, view.count_for(training_requests(:responded_woodworking_request).training_topic)
  end

  test 'a member who trains nothing is not shown the counts' do
    view = TrainingCatalogOpenRequests.new(users(:three))

    assert_not view.shown?
    assert_not view.attention?(@laser)
  end

  test 'the public-view stand-in is not shown the counts' do
    view = TrainingCatalogOpenRequests.new(User.new(is_admin: false))

    assert_not view.shown?
    assert_not view.attention?(@laser)
  end
end
