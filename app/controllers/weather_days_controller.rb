class WeatherDaysController < ApplicationController
  def show
    @day = WeatherDay.find_by!(date: params[:date])
    authorize @day
    # Way back to the stay it was opened from
    @reservation = Reservation.find_by(id: params[:stay])
  end
end
