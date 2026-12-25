require "webmock/rspec"

# Browser and app server stay reachable
local_hosts = [ ENV["SELENIUM_URL"] && URI(ENV["SELENIUM_URL"]).host, "0.0.0.0", Capybara.app_host && URI(Capybara.app_host).host ]
WebMock.disable_net_connect!(allow_localhost: true, allow: local_hosts.compact)

module StripeHelpers
  SESSIONS_URL = "https://api.stripe.com/v1/checkout/sessions".freeze

  def enable_stripe(key = "sk_test_dummy")
    allow(Rails.configuration.x).to receive(:stripe_secret_key).and_return(key)
    allow(Stripe).to receive(:max_network_retries).and_return(0)
  end

  def stripe_session(id: "cs_test_1", status: "open")
    url = "https://checkout.stripe.com/c/pay/#{id}" if status == "open"
    { status: 200, headers: { "Content-Type" => "application/json" },
      body: { id:, object: "checkout.session", status:, url: }.to_json }
  end

  def stripe_error(status, type: "invalid_request_error")
    { status:, headers: { "Content-Type" => "application/json" }, body: { error: { type:, message: "Nope" } }.to_json }
  end
end

RSpec.configure { |config| config.include StripeHelpers }
