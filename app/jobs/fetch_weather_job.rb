# The last forecast stays when this fails
class FetchWeatherJob < ApplicationJob
  retry_on Weather::Unavailable, wait: :polynomially_longer, attempts: 4
  discard_on(Weather::Rejected) { |_job, error| Rails.error.report(error, handled: true, severity: :error) }

  def perform
    Weather::FetchService.new.call
  end
end
