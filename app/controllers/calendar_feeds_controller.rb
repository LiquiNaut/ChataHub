# Calendar apps cannot sign in, the token can
class CalendarFeedsController < ActionController::API
  def show
    return head :not_found unless User.find_by_calendar_feed_token(params[:token])

    feed = CalendarFeed.new(Cabin.first!) { |reservation| reservation_url(reservation) }
    render plain: feed.to_ical, content_type: "text/calendar"
  end
end
