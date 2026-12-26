class PaymentsController < ApplicationController
  before_action :set_reservation

  rescue_from Payments::Unavailable, with: :payment_unavailable
  rescue_from Payments::Rejected, with: :payment_rejected

  # After booking and from reminder emails
  def new
    authorize @reservation, :show_payment?
    return redirect_to reservation_payment_path(@reservation) if @reservation.money_sent?
    return payments_off unless Payments.enabled?

    authorize @reservation, :pay?
  end

  def create
    authorize @reservation, :show_payment?
    return payments_off unless Payments.enabled?

    authorize @reservation, :pay?

    url = Payments::CheckoutService.new(@reservation).call(
      success_url: reservation_payment_url(@reservation), cancel_url: reservations_url
    )
    redirect_to url || reservation_payment_path(@reservation), allow_other_host: true, status: :see_other
  end

  # Return page, anyone can open the address
  def show
    authorize @reservation, :show_payment?
    check_pending_payment
    redirect_to reservations_path unless @reservation.money_sent?
  end

  private

  def set_reservation
    @reservation = Reservation.find(params[:reservation_id])
  end

  def check_pending_payment
    payment = @reservation.payments.pending.where.not(provider_payment_id: nil).first
    return unless payment && Payments::StripeStrategy.enabled?

    payment.verify! if Payments::StripeStrategy.new.find_session(payment.provider_payment_id).status == "complete"
    @reservation.payments.reset
  rescue Payments::Unavailable
    ConfirmPaymentJob.perform_later(payment.provider_payment_id)
    flash[:notice] = "Stav platby overíme o chvíľu. Ak si už zaplatil, neplať znova."
  end

  # Old reminder emails still link here
  def payments_off
    redirect_to reservations_path, alert: "Cez aplikáciu sa teraz neplatí."
  end

  def payment_unavailable(error)
    Rails.error.report(error, handled: true)
    redirect_to reservations_path, alert: "Platobná brána neodpovedá. Skús to o chvíľu, rezervácia ostáva v poriadku."
  end

  def payment_rejected(error)
    Rails.error.report(error, handled: true)
    redirect_to reservations_path, alert: "Platbu sa nepodarilo spustiť. Rezervácia ostáva v poriadku."
  end
end
