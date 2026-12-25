class AllowOnePendingPaymentPerReservation < ActiveRecord::Migration[8.1]
  def change
    add_index :payments, :reservation_id, unique: true, where: "status = 0", name: "index_payments_one_pending_per_reservation"
  end
end
