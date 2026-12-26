# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# The cabin, every environment
Cabin.find_or_create_by!(name: "Ondrášová") do |cabin|
  cabin.location = "Veľké Uherce, Ondrášová"
  cabin.capacity = 10
  cabin.price_per_person_night_cents = 250
end

# Dev login
if Rails.env.development?
  User.find_or_create_by!(email: "admin@chatahub.test") do |user|
    user.name = "Admin"
    user.password = "admin-na-chate"
    user.role = :admin
  end
end
