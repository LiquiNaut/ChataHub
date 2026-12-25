class AddPaymentRemindersToReservations < ActiveRecord::Migration[8.1]
  def change
    add_column :reservations, :payment_reminded_at, :datetime
    add_column :reservations, :overdue_reminded_at, :datetime
  end
end
