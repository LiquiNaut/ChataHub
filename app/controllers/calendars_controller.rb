class CalendarsController < ApplicationController
  def show
    authorize :calendar
    @calendar = CalendarMonth.new(month: CalendarMonth.parse(params[:month]), cabin: current_cabin)
  end
end
