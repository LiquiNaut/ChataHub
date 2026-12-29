# Tells open calendars to load their own version
class CalendarSignal
  STREAM = "calendar"

  def self.broadcast
    Turbo::StreamsChannel.broadcast_action_to(STREAM, action: :reload_frame, target: "calendar", render: false,
                                                      attributes: { "request-id": Turbo.current_request_id })
  rescue Redis::BaseError => e
    # Live updates are extra, the change is saved
    Rails.error.report(e, handled: true)
  end
end
