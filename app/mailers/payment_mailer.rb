class PaymentMailer < ApplicationMailer
  helper FormatHelper

  def paid(payment)
    @payment = payment
    @reservation = payment.reservation
    mail to: @reservation.user.email, subject: "Pobyt na chate je zaplatený"
  end
end
