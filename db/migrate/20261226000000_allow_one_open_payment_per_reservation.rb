class AllowOneOpenPaymentPerReservation < ActiveRecord::Migration[8.1]
  # Pending or verifying
  def change
    remove_index :payments, :reservation_id, unique: true, where: "status = 0", name: "index_payments_one_pending_per_reservation"
    add_index :payments, :reservation_id, unique: true, where: "status IN (0, 3)", name: "index_payments_one_open_per_reservation"
  end
end
