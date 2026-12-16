module ParkingClearancesHelper
  def parking_clearance_time(time)
    return '—' if time.blank?

    time.in_time_zone.strftime('%B %-d, %Y at %-l:%M %p %Z')
  end

  # The page is reachable without signing in, so it names no one but the person who opened it.
  def parking_cleared_summary(notice, member)
    when_text = parking_clearance_time(notice.cleared_at)
    who = if notice.cleared_by == member
            'you'
          elsif notice.cleared_by.present?
            'someone else'
          end
    return "Cleared on #{when_text}. You're all set." if who.nil?

    "Cleared by #{who} on #{when_text}. You're all set."
  end
end
