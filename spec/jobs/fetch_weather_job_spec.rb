require "rails_helper"

RSpec.describe FetchWeatherJob, type: :job do
  include ActiveJob::TestHelper

  it "tries again when the service is down" do
    stub_request(:get, /open-meteo/).to_return(status: 503)

    expect { described_class.perform_now }.to have_enqueued_job(described_class)
  end

  it "reports a refusal and does not repeat it" do
    stub_request(:get, /open-meteo/).to_return(status: 400)
    expect(Rails.error).to receive(:report).with(instance_of(Weather::Rejected), hash_including(handled: true))

    expect { described_class.perform_now }.not_to have_enqueued_job
  end
end
