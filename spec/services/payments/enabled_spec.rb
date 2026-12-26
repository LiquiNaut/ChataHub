require "rails_helper"

RSpec.describe Payments do
  def production(key:, since:)
    enable_stripe(key)
    allow(Rails.env).to receive(:production?).and_return(true)
    allow(Rails.configuration.x).to receive(:payments_since).and_return(since)
  end

  it "follows the key outside production" do
    expect(described_class).not_to be_enabled

    enable_stripe
    expect(described_class).to be_enabled
  end

  it "needs a live key and a start day in production" do
    production(key: "sk_live_x", since: Date.current)
    expect(described_class).to be_enabled

    production(key: "sk_live_x", since: nil)
    expect(described_class).not_to be_enabled
    production(key: "sk_live_x", since: Date.tomorrow)
    expect(described_class).not_to be_enabled
    production(key: "sk_test_x", since: Date.current)
    expect(described_class).not_to be_enabled
  end
end
