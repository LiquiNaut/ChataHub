# Photo album, made from the date a photo was taken
class Season
  NAMES = { 3 => "Jar", 6 => "Leto", 9 => "Jeseň", 12 => "Zima" }.freeze

  attr_reader :start

  def self.parse(key)
    new(Date.strptime(key.to_s[/\A\d{4}-\d{2}\z/].to_s, "%Y-%m"))
  rescue Date::Error
    nil
  end

  # December belongs to the next year's winter
  def initialize(date)
    @start = date.beginning_of_month << (date.month % 3)
  end

  def key = start.strftime("%Y-%m")
  def dates = start...(start >> 3)

  def name
    years = start.month == 12 ? "#{start.year}/#{(start.year + 1) % 100}" : start.year
    "#{NAMES.fetch(start.month)} #{years}"
  end

  def ==(other) = other.is_a?(Season) && start == other.start
  alias_method :eql?, :==
  def hash = start.hash
end
