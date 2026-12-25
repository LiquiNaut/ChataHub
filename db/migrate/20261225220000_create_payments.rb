class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :reservation, null: false, foreign_key: true
      t.integer :amount_cents, null: false
      t.integer :status, null: false, default: 0
      t.string :provider, null: false
      t.string :provider_payment_id
      t.datetime :paid_at

      t.timestamps

      # One paid payment per reservation
      t.index :reservation_id, unique: true, where: "status = 1", name: "index_payments_one_paid_per_reservation"
      t.index [ :provider, :provider_payment_id ], unique: true

      t.check_constraint "amount_cents > 0", name: "amount_cents_positive"
      t.check_constraint "(status = 1) = (paid_at IS NOT NULL)", name: "paid_at_matches_status"
    end
  end
end
