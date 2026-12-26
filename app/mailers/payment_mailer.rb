class PaymentMailer < ApplicationMailer
  helper FormatHelper

  def paid(payment)
    @payment = payment
    mail_booker payment.reservation, "Pobyt na chate je zaplatený"
  end

  # Day after check-out
  def due(reservation)
    mail_booker reservation, "Nezabudni zaplatiť pobyt na chate"
  end

  # Day after the due date
  def overdue(reservation)
    mail_booker reservation, "Pobyt na chate je po splatnosti"
  end

  private

  def mail_booker(reservation, subject)
    return if reservation.user.access_revoked?

    @reservation = reservation
    mail to: reservation.user.email, subject:
  end
end
