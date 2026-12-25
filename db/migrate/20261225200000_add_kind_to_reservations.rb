class AddKindToReservations < ActiveRecord::Migration[8.1]
  def change
    add_column :reservations, :kind, :integer, null: false, default: 0
  end
end
