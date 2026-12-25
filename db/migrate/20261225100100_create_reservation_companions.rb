class CreateReservationCompanions < ActiveRecord::Migration[8.1]
  def change
    create_table :reservation_companions do |t|
      # Covered by the unique index
      t.references :reservation, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end

    add_index :reservation_companions, %i[reservation_id user_id], unique: true
  end
end
