require 'test_helper'

module ParkingNotices
  class IssueTest < ActiveSupport::TestCase
    setup do
      @staff = users(:one)
      @member = users(:two)
      @other = users(:three)
    end

    test 'staff issue a ticket to the members they name' do
      result = Issue.call(actor: @staff, attributes: ticket_attributes, member_ids: [@member.id.to_s, ''])

      assert result.success?
      notice = result.notice
      assert notice.persisted?
      assert notice.ticket?
      assert_equal @staff, notice.issued_by
      assert_equal [@member], notice.members.to_a
    end

    test 'staff may issue a ticket nobody is named on' do
      result = Issue.call(actor: @staff, attributes: ticket_attributes, member_ids: nil)

      assert result.success?
      assert_empty result.notice.members
    end

    test 'staff issue journals the notice for each member' do
      assert_difference -> { Journal.where(action: 'parking_ticket_issued', user: @member).count }, 1 do
        Issue.call(actor: @staff, attributes: ticket_attributes, member_ids: [@member.id])
      end
    end

    test 'the opened event names the actor' do
      notice = Issue.call(actor: @staff, attributes: ticket_attributes, member_ids: [@member.id]).notice

      assert_equal @staff, notice.events.find_by(event_type: 'opened').actor
    end

    test 'a permit with no members is invalid' do
      result = nil
      assert_no_difference 'ParkingNotice.count' do
        result = Issue.call(actor: @staff, attributes: permit_attributes, member_ids: [])
      end

      assert_equal :invalid, result.error
      assert_not result.success?
      assert result.notice.errors[:members].any?
    end

    test 'self service always issues an active permit with the issuer on it' do
      attributes = permit_attributes.merge(notice_type: 'ticket', status: 'cleared')
      result = Issue.call(actor: @member, attributes: attributes, member_ids: [], self_service: true)

      assert result.success?
      assert result.notice.permit?
      assert result.notice.active?
      assert_equal [@member], result.notice.members.to_a
    end

    test 'self service journals the permit' do
      assert_difference -> { Journal.where(action: 'parking_permit_issued', user: @member).count }, 1 do
        Issue.call(actor: @member, attributes: permit_attributes, member_ids: [], self_service: true)
      end
    end

    test 'self service only adds members the issuer could pick' do
      @other.update_columns(profile_visibility: 'private')
      result = Issue.call(actor: @member, attributes: permit_attributes, member_ids: [@other.id], self_service: true)

      assert result.success?
      assert_equal [@member], result.notice.members.to_a
    end

    test 'self service refuses a permit longer than the self-service maximum' do
      attributes = permit_attributes.merge(expires_at: 15.days.from_now)
      result = nil
      assert_no_difference 'ParkingNotice.count' do
        result = Issue.call(actor: @member, attributes: attributes, member_ids: [], self_service: true)
      end

      assert_equal :invalid, result.error
      assert_includes result.notice.errors[:expires_at], 'must be within 2 weeks'
    end

    test 'each member is issued an email whose clear link is theirs' do
      notice = Issue.call(
        actor: @staff, attributes: permit_attributes, member_ids: [@member.id, @other.id]
      ).notice
      member_body = nil

      [@member, @other].each do |person|
        body = delivered_body(issued_mail(notice, person))
        member_body = body if person == @member
        membership = membership_from(body)
        assert_equal [notice.id, person.id], [membership.parking_notice_id, membership.user_id]
      end
      post_clearance(member_body)
      assert_equal @member, notice.reload.cleared_by
      assert_equal 1, notice.events.where(event_type: 'cleared').count
    end

    test 'staff are not held to the self-service maximum' do
      attributes = permit_attributes.merge(expires_at: 60.days.from_now)

      assert Issue.call(actor: @staff, attributes: attributes, member_ids: [@member.id]).success?
    end

    private

    def issued_mail(notice, person)
      QueuedMail.where(recipient: person, mailer_action: 'parking_permit_issued')
                .where("mailer_args ->> 'parking_notice_id' = ?", notice.id.to_s).order(:id).last
    end

    def delivered_body(mail)
      assert_includes mail.body_html, ParkingNotices::ClearLink::HTML_MARKER
      mail.update!(status: 'approved')
      mail.deliver_now!
      message = ActionMailer::Base.deliveries.last
      message.html_part&.body&.decoded || message.body.decoded
    end

    def membership_from(body)
      token = Rack::Utils.unescape_path(body[%r{parking_clear/([^"'\s<]+)}, 1].to_s)
      ParkingNoticeMember.find_by_token_for(:email_clearance, token)
    end

    def post_clearance(body)
      token = Rack::Utils.unescape_path(body[%r{parking_clear/([^"'\s<]+)}, 1].to_s)
      session = ActionDispatch::Integration::Session.new(Rails.application)
      session.host! 'www.example.com'
      session.post "/parking_clear/#{token}"
    end

    def ticket_attributes
      { notice_type: 'ticket', description: 'Left on bench', location: 'Main Area', expires_at: 3.days.from_now }
    end

    def permit_attributes
      { notice_type: 'permit', description: 'Project', location: 'Woodshop', expires_at: 3.days.from_now }
    end
  end
end
