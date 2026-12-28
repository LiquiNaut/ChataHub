class CreateGuideSections < ActiveRecord::Migration[8.1]
  def change
    create_table :guide_sections do |t|
      t.string :title, null: false
      t.text :body, null: false
      t.timestamps
    end
  end
end
