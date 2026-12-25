class CreateWeatherDays < ActiveRecord::Migration[8.1]
  def change
    create_table :weather_days do |t|
      t.date :date, null: false, index: { unique: true }
      t.integer :code, null: false
      t.float :temperature_max, null: false
      t.float :temperature_min, null: false
      t.integer :rain_probability

      t.timestamps
    end
  end
end
