class RenameCabinPriceToPerPerson < ActiveRecord::Migration[8.1]
  def change
    rename_column :cabins, :price_per_night_cents, :price_per_person_night_cents
  end
end
