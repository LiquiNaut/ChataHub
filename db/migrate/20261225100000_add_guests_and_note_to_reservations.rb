class AddGuestsAndNoteToReservations < ActiveRecord::Migration[8.1]
  def change
    add_column :reservations, :extra_guests_count, :integer, null: false, default: 0
    add_column :reservations, :note, :text
    add_check_constraint :reservations, "extra_guests_count BETWEEN 0 AND 20", name: "extra_guests_count_in_range"
  end
end
