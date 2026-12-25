module WeatherHelper
  WEATHER_ICONS = { clear: "☀️", partly_cloudy: "⛅", cloudy: "☁️", fog: "🌫️", rain: "🌧️", snow: "❄️", storm: "⛈️" }.freeze

  def weather_icon(day) = WEATHER_ICONS.fetch(day.kind)
  def weather_name(day) = t(day.kind, scope: "weather.kinds")
  def degrees(value) = "#{value.round}°"
end
