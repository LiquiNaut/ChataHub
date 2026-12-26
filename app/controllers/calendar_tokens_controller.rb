# Loaded into the profile, never saved offline
class CalendarTokensController < ApplicationController
  before_action -> { authorize :calendar, :show? }

  def show
  end

  # A new address stops the old one
  def create
    current_user.reset_calendar_token!
    redirect_to calendar_token_path
  end
end
