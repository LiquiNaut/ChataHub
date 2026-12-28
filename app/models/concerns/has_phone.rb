module HasPhone
  extend ActiveSupport::Concern

  PHONE_PREFIX = "+421".freeze
  # Slovak and Czech numbers have 9 digits
  PHONE_FORMAT = /\A\+(?:42[01]\d{9}|(?!42[01])[1-9]\d{7,14})\z/

  included do
    # Only the prefilled prefix means no phone
    normalizes :phone, with: ->(phone) {
      number = phone.gsub(/[\s\-()]/, "").sub(/\A00/, "+").sub(/\A0(?=[1-9])/, PHONE_PREFIX).sub(/\A\+4210/, PHONE_PREFIX)
      number unless number.in?([ "", "+", PHONE_PREFIX ])
    }

    validates :phone, format: { with: PHONE_FORMAT }, allow_nil: true
  end
end
