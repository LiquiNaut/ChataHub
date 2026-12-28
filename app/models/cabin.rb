# == Schema Information
#
# Table name: cabins
#
#  id                           :bigint           not null, primary key
#  capacity                     :integer          not null
#  location                     :string           not null
#  name                         :string           not null
#  price_per_person_night_cents :integer          not null
#  created_at                   :datetime         not null
#  updated_at                   :datetime         not null
#

class Cabin < ApplicationRecord
  has_many :reservations, dependent: :restrict_with_error
  has_many :call_contacts, dependent: :destroy

  validates :name, :location, presence: true
  validates :capacity, presence: true, numericality: { greater_than: 0, only_integer: true }
  validates :price_per_person_night_cents, presence: true, numericality: { greater_than: 0, only_integer: true }

  # Nobody calls themselves
  def contacts_to_call(user)
    contacts = call_contacts.order(:id).to_a
    contacts.any? { |contact| contact.phone == user.phone } ? [] : contacts
  end
end
