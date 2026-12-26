module Weather
  # Stores the forecast from Open-Meteo, free without a key
  class FetchService
    URL = "https://api.open-meteo.com/v1/forecast"
    # Veľké Uherce, village is precise enough
    QUERY = {
      latitude: 48.61, longitude: 18.44, timezone: "Europe/Bratislava", forecast_days: 16,
      daily: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,apparent_temperature_max," \
             "apparent_temperature_min,rain_sum,snowfall_sum,wind_speed_10m_max,wind_gusts_10m_max,sunrise,sunset",
      hourly: "weather_code,temperature_2m,precipitation_probability,is_day"
    }.freeze
    NETWORK_ERRORS = [ Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError ].freeze

    def call
      days = parse(download)
      WeatherDay.transaction do
        # Rails skips updated_at of unchanged rows
        WeatherDay.upsert_all(days.map { |day| day.merge(updated_at: Time.current) }, unique_by: :date)
        WeatherDay.where(date: ...Date.current).delete_all
      end
    end

    private

    def download
      response = HTTParty.get(URL, query: QUERY, timeout: 10, format: :plain)
      return response.body if response.code == 200
      raise Unavailable, "Open-Meteo answered #{response.code}" if response.code == 429 || response.code >= 500

      raise Rejected, "Open-Meteo answered #{response.code}: #{response.body.to_s.first(200)}"
    rescue *NETWORK_ERRORS => e
      raise Unavailable, "Open-Meteo: #{e.class}"
    end

    # The last days can miss values
    def parse(body)
      forecast = JSON.parse(body)
      hours = hours_by_date(rows(forecast.fetch("hourly"), QUERY[:hourly]))
      days = rows(forecast.fetch("daily"), QUERY[:daily]).filter_map do |day|
        next unless day["weather_code"] && day["temperature_2m_max"] && day["temperature_2m_min"]

        { date: Date.iso8601(day["time"]), code: Integer(day["weather_code"]), temperature_max: Float(day["temperature_2m_max"]),
          temperature_min: Float(day["temperature_2m_min"]), rain_probability: day["precipitation_probability_max"],
          details: details(day).merge(hours: hours.fetch(day["time"], [])) }
      end
      days.presence || raise(Rejected, "Open-Meteo sent no days")
    rescue JSON::ParserError, KeyError, IndexError, TypeError, ArgumentError, NoMethodError => e
      raise Rejected, "Open-Meteo sent an unexpected answer: #{e.class}"
    end

    # Columns to one hash per day or hour
    def rows(table, names)
      names = [ "time", *names.split(",") ]
      names.map { |name| table.fetch(name) }.transpose.map { |values| names.zip(values).to_h }
    end

    def details(day)
      {
        feels_max: number(day["apparent_temperature_max"]), feels_min: number(day["apparent_temperature_min"]),
        rain: number(day["rain_sum"]), snow: number(day["snowfall_sum"]),
        wind: number(day["wind_speed_10m_max"]), gusts: number(day["wind_gusts_10m_max"]),
        sunrise: clock(day["sunrise"]), sunset: clock(day["sunset"])
      }
    end

    # Three hours together, the worst weather wins
    def hours_by_date(hours)
      hours.group_by { |hour| hour["time"][0, 10] }.transform_values do |day|
        day.each_slice(3).filter_map do |slice|
          first = slice.first
          codes = slice.filter_map { |hour| hour["weather_code"] }
          next unless codes.any? && first["temperature_2m"]

          { hour: Integer(first["time"][11, 2], 10), code: Integer(codes.max), temperature: Float(first["temperature_2m"]),
            rain_probability: slice.filter_map { |hour| hour["precipitation_probability"] }.max, night: first["is_day"] == 0 }
        end
      end
    end

    def number(value) = value && Float(value)
    def clock(time) = time && Time.iso8601("#{time}:00Z").strftime("%-H:%M")
  end
end
