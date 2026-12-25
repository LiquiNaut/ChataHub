module WeatherHelper
  WEATHER_ICONS = { clear: "☀️", partly_cloudy: "⛅", cloudy: "☁️", fog: "🌫️", rain: "🌧️", snow: "❄️", storm: "⛈️" }.freeze

  def weather_icon(day) = WEATHER_ICONS.fetch(day.kind)
  def weather_label(day) = "počasie #{t(day.kind, scope: "weather.kinds").downcase} #{degrees(day.temperature_max)}"

  def open_meteo_link
    link_to "Open-Meteo.com", "https://open-meteo.com/", target: "_blank", rel: "noopener", class: "underline"
  end

  def degrees(value) = "#{value.round}°"
end
