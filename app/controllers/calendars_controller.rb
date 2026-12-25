class CalendarsController < ApplicationController
  def show
    authorize :calendar
    @calendar = CalendarMonth.new(month: CalendarMonth.parse(params[:month]), cabin: current_cabin)
    @notes = Note.includes(:user).highlights unless turbo_frame_request?
  end
end
