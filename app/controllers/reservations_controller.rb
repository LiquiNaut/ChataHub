class ReservationsController < ApplicationController
  helper_method :companion_options

  def index
    authorize Reservation
    reservations = policy_scope(Reservation).stay.includes(:companions, :payments)
    @sections = {
      "Nadchádzajúce" => reservations.not_cancelled.upcoming,
      "Minulé" => reservations.not_cancelled.past,
      "Zrušené" => reservations.cancelled.order(check_in: :desc)
    }.transform_values(&:to_a).reject { |_, list| list.empty? }
  end

  def show
    @reservation = Reservation.find(params[:id])
    authorize @reservation
  end

  def new
    @reservation = current_user.reservations.build(cabin: current_cabin, **prefill_params)
    @reservation.kind = :block if overdue_stays.any? && policy(Reservation).block?
    authorize @reservation
  end

  def create
    @reservation = current_user.reservations.build(reservation_params.merge(cabin: current_cabin))
    authorize @reservation

    if @reservation.save
      Reservations::Notifier.new(@reservation).added
      redirect_to_created
    else
      render :new, status: :unprocessable_content
    end
  end

  def cancel
    @reservation = Reservation.find(params[:id])
    authorize @reservation
    Reservations::CancelService.new(@reservation, by: current_user).call
    redirect_back_or_to reservations_path, notice: @reservation.block? ? "Blokovanie je zrušené." : "Rezervácia je zrušená."
  end

  def no_show
    @reservation = Reservation.find(params[:id])
    authorize @reservation
    @reservation.mark_no_show!
    redirect_back_or_to reservations_path, notice: "Rezervácia je označená ako „neprišiel som“ – bez poplatku."
  end

  private

  # Blocks live only in the calendar
  def redirect_to_created
    if @reservation.block?
      redirect_to calendar_path(month: @reservation.check_in.strftime("%Y-%m")), notice: "Termín je zablokovaný."
    elsif helpers.online_payment?(@reservation)
      redirect_to new_reservation_payment_path(@reservation)
    else
      redirect_to reservations_path, notice: "Rezervácia je potvrdená."
    end
  end

  # Dates picked in the calendar
  def prefill_params
    params.permit(:check_in, :check_out).to_h.symbolize_keys
  end

  def reservation_params
    params.expect(reservation: [ :kind, :check_in, :check_out, :extra_guests_count, :note, :agreed, { companion_ids: [] } ])
  end

  def companion_options
    @companion_options ||= User.with_access.not_admin.where.not(id: current_user).order(:name)
  end
end
