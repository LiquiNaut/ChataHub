class CreateCallContacts < ActiveRecord::Migration[8.1]
  def change
    create_table :call_contacts do |t|
      t.references :cabin, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :phone, null: false
      t.timestamps

      t.index %i[cabin_id phone], unique: true
    end
    add_column :reservations, :agreed_at, :datetime
  end
end
