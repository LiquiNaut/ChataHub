class ReservationsController < ApplicationController
  def index
    authorize Reservation
    reservations = policy_scope(Reservation)
    @upcoming = reservations.upcoming.to_a
    @past = reservations.past.to_a
  end

  def new
    @reservation = current_user.reservations.build(cabin: current_cabin)
    authorize @reservation
  end

  def create
    @reservation = current_user.reservations.build(reservation_params.merge(cabin: current_cabin))
    authorize @reservation

    if @reservation.save
      redirect_to reservations_path, notice: "Rezervácia je potvrdená."
    else
      render :new, status: :unprocessable_content
    end
  end

  def cancel
    @reservation = Reservation.find(params[:id])
    authorize @reservation
    @reservation.cancel!
    redirect_to reservations_path, notice: "Rezervácia je zrušená."
  end

  def no_show
    @reservation = Reservation.find(params[:id])
    authorize @reservation
    @reservation.mark_no_show!
    redirect_to reservations_path, notice: "Rezervácia je označená ako „neprišiel som“ – bez poplatku."
  end

  private

  def reservation_params
    params.expect(reservation: %i[check_in check_out])
  end
end
