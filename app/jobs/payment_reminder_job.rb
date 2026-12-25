# Daily, a missed day is caught up
class PaymentReminderJob < ApplicationJob
  def perform
    remind Reservation.overdue, :overdue_reminded_at, :overdue
    remind Reservation.awaiting_payment.where.not(id: Reservation.overdue), :payment_reminded_at, :due
  end

  private

  def remind(stays, column, email)
    stays.where(column => nil).find_each do |stay|
      # Only one run wins, paid ones drop out
      claimed = stays.where(id: stay.id, column => nil).update_all(column => Time.current)
      PaymentMailer.public_send(email, stay).deliver_later if claimed == 1
    end
  end
end
