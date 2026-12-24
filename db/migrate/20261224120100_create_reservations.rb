class CreateReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservations do |t|
      t.references :user, null: false, foreign_key: true
      t.references :cabin, null: false, foreign_key: true
      t.date :check_in, null: false
      t.date :check_out, null: false
      t.integer :status, null: false, default: 0
      t.integer :price_per_person_night_cents, null: false
      t.integer :total_cents, null: false

      t.timestamps
    end

    add_check_constraint :reservations, "check_out > check_in", name: "check_out_after_check_in"
  end
end
