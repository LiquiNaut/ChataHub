module Payments
  # Provider is down, try later
  class Unavailable < StandardError; end
  # Provider refused, trying again won't help
  class Rejected < StandardError; end
  class InvalidKey < Rejected; end
  class NotPayable < Rejected; end
  # Money arrived, but something is off
  class NeedsAttention < StandardError; end

  # Off means nobody owes anything
  def self.enabled?
    return false unless StripeStrategy.enabled? && since&.<=(Date.current)

    StripeStrategy.live? || !Rails.env.production?
  end

  # Stays that ended earlier are never owed
  def self.since
    Rails.configuration.x.payments_since || (Date.new(2026) unless Rails.env.production?)
  end
end
