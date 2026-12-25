module Weather
  # Stores the forecast from Open-Meteo, free without a key
  class FetchService
    URL = "https://api.open-meteo.com/v1/forecast"
    # Veľké Uherce, village is precise enough
    QUERY = {
      latitude: 48.61, longitude: 18.44, timezone: "Europe/Bratislava", forecast_days: 16,
      daily: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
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
      daily = JSON.parse(body).fetch("daily")
      columns = %w[time weather_code temperature_2m_max temperature_2m_min precipitation_probability_max].map { |key| daily.fetch(key) }
      days = columns.transpose.filter_map do |date, code, max, min, rain|
        next unless code && max && min

        { date: Date.iso8601(date), code: Integer(code), temperature_max: Float(max), temperature_min: Float(min), rain_probability: rain }
      end
      days.presence || raise(Rejected, "Open-Meteo sent no days")
    rescue JSON::ParserError, KeyError, IndexError, TypeError, ArgumentError, NoMethodError => e
      raise Rejected, "Open-Meteo sent an unexpected answer: #{e.class}"
    end
  end
end
