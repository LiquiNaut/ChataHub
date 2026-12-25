# Stays and blocks for calendar apps
class CalendarFeed
  def initialize(cabin, &url)
    @cabin = cabin
    @url = url
  end

  def to_ical
    calendar = Icalendar::Calendar.new
    calendar.prodid = "-//ChataHub//SK"
    calendar.publish
    calendar.append_custom_property("X-WR-CALNAME", "Chata")
    calendar.append_custom_property("X-PUBLISHED-TTL", "PT1H")
    reservations.each { |reservation| calendar.add_event(event(reservation)) }
    calendar.to_ical
  end

  private

  def reservations
    booked = @cabin.reservations.not_cancelled
    # Blocks show no people
    booked.stay.includes(:user, :companions) + booked.block
  end

  # Notes stay in the app
  def event(reservation)
    Icalendar::Event.new.tap do |event|
      event.uid = "reservation-#{reservation.id}@chatahub"
      event.dtstamp = Icalendar::Values::DateTime.new(reservation.updated_at.utc, "tzid" => "UTC")
      event.dtstart = Icalendar::Values::Date.new(reservation.check_in)
      event.dtend = Icalendar::Values::Date.new(reservation.check_out)
      event.summary = reservation.block? ? "Chata: nedostupná" : "Chata: #{reservation.user.name}"
      event.description = "Idú: #{reservation.people.join(", ")}" if reservation.stay?
      event.location = @cabin.location
      event.url = @url.call(reservation)
      # Never marks the family as busy
      event.transp = "TRANSPARENT"
    end
  end
end
