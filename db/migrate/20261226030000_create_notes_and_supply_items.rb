class CreateNotesAndSupplyItems < ActiveRecord::Migration[8.1]
  def change
    create_table :notes do |t|
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false
      t.boolean :pinned, null: false, default: false

      t.timestamps
    end

    create_table :supply_items do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :done, null: false, default: false

      t.timestamps
    end
  end
end
