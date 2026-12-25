module Payments
  # Provider is down, try later
  class Unavailable < StandardError; end
  # Provider refused, trying again won't help
  class Rejected < StandardError; end
end
