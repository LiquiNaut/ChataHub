class AddArrivalRemindedAtToReservations < ActiveRecord::Migration[8.1]
  def change
    add_column :reservations, :arrival_reminded_at, :datetime
  end
end
