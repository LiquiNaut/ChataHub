# Read-only, only the system marks payments
class PaymentOverviewsController < ApplicationController
  def show
    authorize :payment_overview
    # Oldest departure first, so overdue lead
    @unpaid_stays = Reservation.awaiting_payment.includes(:user, :payments).order(:check_out).to_a
    @verifying_stays = Reservation.verifying_payment.includes(:user, :payments).order(:check_out).to_a
    @received = { Date.current.year => 0 }.merge(Payment.received_by_year)
    @year = @received.keys.find { |year| year.to_s == params[:year] } || Date.current.year
  end
end
