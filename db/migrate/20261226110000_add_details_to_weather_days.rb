class AddDetailsToWeatherDays < ActiveRecord::Migration[8.1]
  def change
    add_column :weather_days, :details, :jsonb, null: false, default: {}
  end
end
