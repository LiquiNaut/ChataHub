module PaymentsHelper
  STATE_TONES = { paid: :paid, verifying: :neutral, unpaid: :unpaid, overdue: :danger }.freeze

  def online_payment?(reservation)
    Payments::StripeStrategy.enabled? && policy(reservation).pay?
  end

  def payment_due?(reservation)
    reservation.payable?
  end
end
