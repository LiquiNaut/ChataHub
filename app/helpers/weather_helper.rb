module WeatherHelper
  WEATHER_ICONS = { clear: "☀️", partly_cloudy: "⛅", cloudy: "☁️", fog: "🌫️", rain: "🌧️", snow: "❄️", storm: "⛈️" }.freeze

  def degrees(value) = "#{value.round}°"
end
