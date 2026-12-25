require "rails_helper"

RSpec.describe Payments::StripeStrategy do
  it "is off without a key" do
    expect(described_class).not_to be_enabled
  end

  it "is on with a test key" do
    enable_stripe

    expect(described_class).to be_enabled
  end

  it "refuses a live key outside production" do
    %w[sk_live_x rk_live_x].each do |key|
      enable_stripe(key)
      expect { described_class.enabled? }.to raise_error(Payments::InvalidKey, /live key/)
    end

    allow(Rails.env).to receive(:production?).and_return(true)
    expect(described_class).to be_enabled
  end
end
