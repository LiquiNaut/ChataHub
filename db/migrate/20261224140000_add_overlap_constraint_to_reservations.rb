class AddOverlapConstraintToReservations < ActiveRecord::Migration[8.1]
  def change
    enable_extension "btree_gist"

    # 1 = cancelled, frees the dates
    add_exclusion_constraint :reservations,
      "cabin_id WITH =, daterange(check_in, check_out) WITH &&",
      using: :gist, where: "status <> 1", name: "reservations_no_overlap"
  end
end
