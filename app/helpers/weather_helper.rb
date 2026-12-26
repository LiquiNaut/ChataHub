module WeatherHelper
  WEATHER_ICONS = { clear: "☀️", partly_cloudy: "⛅", cloudy: "☁️", fog: "🌫️", rain: "🌧️", snow: "❄️", storm: "⛈️" }.freeze
  NIGHT_ICONS = { clear: "🌙", partly_cloudy: "☁️" }.freeze

  # Takes a day or an hour
  def weather_icon(forecast)
    night_icon = NIGHT_ICONS[forecast.kind] if forecast.night?
    night_icon || WEATHER_ICONS.fetch(forecast.kind)
  end

  def weather_name(forecast) = t(forecast.kind, scope: "weather.kinds")
  def degrees(value) = "#{value.round}°"

  # Only what the service sent
  def weather_facts(day)
    facts = day.details
    {
      "Pocitovo" => ("#{degrees(facts["feels_max"])} / #{degrees(facts["feels_min"])}" if facts["feels_max"] && facts["feels_min"]),
      "Dážď" => weather_amount(facts["rain"], "mm"),
      "Sneh" => weather_amount(facts["snow"], "cm"),
      "Vietor" => ("#{facts["wind"].round} km/h" if facts["wind"]),
      "Nárazy vetra" => ("#{facts["gusts"].round} km/h" if facts["gusts"]),
      "Východ a západ slnka" => ("#{facts["sunrise"]} – #{facts["sunset"]}" if facts["sunrise"] && facts["sunset"])
    }.compact
  end

  private

  def weather_amount(value, unit)
    "#{number_with_precision(value, precision: 1, strip_insignificant_zeros: true)} #{unit}" if value&.positive?
  end
end
