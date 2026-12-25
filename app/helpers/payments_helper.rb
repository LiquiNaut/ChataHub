module PaymentsHelper
  STATE_TONES = { paid: :paid, unpaid: :unpaid, overdue: :danger }.freeze

  def payment_due?(reservation)
    reservation.payment_state.in?(%i[unpaid overdue])
  end
end
