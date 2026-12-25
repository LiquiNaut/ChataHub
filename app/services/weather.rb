module Weather
  # Service is down, try later
  class Unavailable < StandardError; end
  # Refused or changed answer, trying again won't help
  class Rejected < StandardError; end
end
