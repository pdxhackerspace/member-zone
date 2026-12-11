require 'test_helper'

class ParkingNoticeMemberTest < ActiveSupport::TestCase
  setup do
    @membership = parking_notice_members(:active_permit_one)
  end

  test 'an email clearance token round-trips to that membership' do
    token = @membership.generate_token_for(:email_clearance)

    assert_equal @membership, ParkingNoticeMember.find_by_token_for(:email_clearance, token)
  end

  test 'an email clearance token expires after 24 hours' do
    token = @membership.generate_token_for(:email_clearance)

    travel 25.hours do
      assert_nil ParkingNoticeMember.find_by_token_for(:email_clearance, token)
    end
  end

  test 'destroying the membership kills the email clearance token' do
    token = @membership.generate_token_for(:email_clearance)
    @membership.destroy!

    assert_nil ParkingNoticeMember.find_by_token_for(:email_clearance, token)
  end

  test 'arrival and email clearance tokens are not interchangeable' do
    email_token = @membership.generate_token_for(:email_clearance)
    arrival_token = @membership.generate_token_for(:arrival_clearance)

    assert_nil ParkingNoticeMember.find_by_token_for(:email_clearance, arrival_token)
    assert_nil ParkingNoticeMember.find_by_token_for(:arrival_clearance, email_token)
  end
end
