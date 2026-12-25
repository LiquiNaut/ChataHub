# A new address stops the old one
class CalendarTokensController < ApplicationController
  def create
    authorize :calendar, :show?
    current_user.reset_calendar_token!
    redirect_to profile_path(anchor: "calendar-feed"), notice: "Adresa kalendára je pripravená."
  end
end
