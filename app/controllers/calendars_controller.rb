class CalendarsController < ApplicationController
  def show
    authorize :calendar
    @calendar = CalendarMonth.new(month: CalendarMonth.parse(params[:month]), cabin: current_cabin)
    return if turbo_frame_request?

    @notes = Note.includes(:user).highlights
    @photos = Photo.last_added.limit(PhotosHelper::STACK.size).to_a
  end
end
