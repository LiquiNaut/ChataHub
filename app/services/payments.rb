module Payments
  # Provider is down, try later
  class Unavailable < StandardError; end
  # Provider refused, trying again won't help
  class Rejected < StandardError; end
  # Money arrived, but something is off
  class NeedsAttention < StandardError; end
end
