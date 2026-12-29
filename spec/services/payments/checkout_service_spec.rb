require "rails_helper"

RSpec.describe Payments::CheckoutService do
  include ActiveJob::TestHelper

  subject(:checkout) { described_class.new(reservation).call(success_url: "http://app/ok", cancel_url: "http://app/back") }

  let(:reservation) { create(:reservation) }
  let(:payment) { reservation.payments.last }

  before { enable_stripe }

  def stub_find(id, status)
    stub_request(:get, "#{StripeHelpers::SESSIONS_URL}/#{id}").to_return(stripe_session(id:, status:))
  end

  it "asks Stripe for the server's amount, by card only" do
    create = stub_request(:post, StripeHelpers::SESSIONS_URL).with { |request|
      body = Rack::Utils.parse_nested_query(request.body)
      item = body["line_items"].values.first["price_data"]
      item["unit_amount"] == reservation.total_cents.to_s && item["currency"] == "eur" &&
        body["allowed_payment_method_types"].values == [ "card" ] && body["success_url"] == "http://app/ok"
    }.to_return(stripe_session)

    expect(checkout).to eq("https://checkout.stripe.com/c/pay/cs_test_1")
    expect(create).to have_been_requested.once
    expect(payment).to have_attributes(status: "pending", provider_payment_id: "cs_test_1", amount_cents: reservation.total_cents)
  end

  it "describes the stay on the payment page" do
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_session)
    reservation.update!(extra_guests_count: 2)
    checkout

    expect(a_request(:post, StripeHelpers::SESSIONS_URL).with { |request|
      product = Rack::Utils.parse_nested_query(request.body)["line_items"].values.first.dig("price_data", "product_data")
      product["name"] == "Pobyt na chate" && product["description"].include?("2 noci · 3 osoby · ")
    }).to have_been_made
  end

  it "sends no personal data" do
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_session)
    checkout

    expect(a_request(:post, StripeHelpers::SESSIONS_URL).with { |request|
      [ reservation.user.email, reservation.user.name ].none? { |text| CGI.unescape(request.body).include?(text) }
    }).to have_been_made
  end

  it "reuses the open page on a second click" do
    create(:payment, reservation: reservation, provider_payment_id: "cs_test_1")
    stub_find("cs_test_1", "open")

    expect(checkout).to eq("https://checkout.stripe.com/c/pay/cs_test_1")
    expect(reservation.payments.count).to eq(1)
  end

  it "uses the same idempotency key while the first click is still running" do
    first = create(:payment, reservation: reservation, provider_payment_id: nil)
    create = stub_request(:post, StripeHelpers::SESSIONS_URL)
      .with(headers: { "Idempotency-Key" => "payment-#{first.id}-#{first.created_at.to_i}" }).to_return(stripe_session)

    checkout

    expect(create).to have_been_requested
    expect(reservation.payments.count).to eq(1)
  end

  it "opens a new page when the old one expired" do
    old = create(:payment, reservation: reservation, provider_payment_id: "cs_test_1")
    stub_find("cs_test_1", "expired")
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_session(id: "cs_test_2"))

    expect(checkout).to eq("https://checkout.stripe.com/c/pay/cs_test_2")
    expect(old.reload).to be_failed
  end

  it "does not offer paying again when Stripe already has the money" do
    create(:payment, reservation: reservation, provider_payment_id: "cs_test_1")
    stub_find("cs_test_1", "complete")

    expect(checkout).to be_nil
    expect(payment).to be_verifying
    expect(ConfirmPaymentJob).to have_been_enqueued.with("cs_test_1")
  end

  it "reports an outage and lets the next try start fresh" do
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_timeout
    expect { checkout }.to raise_error(Payments::Unavailable)
    expect(payment).to be_failed

    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_error(503, type: "api_error"))
    expect { described_class.new(reservation).call(success_url: "a", cancel_url: "b") }.to raise_error(Payments::Unavailable)
  end

  it "tells a refusal from an outage" do
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_error(400))
    expect { checkout }.to raise_error(Payments::Rejected)

    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_error(401))
    expect { described_class.new(reservation).call(success_url: "a", cancel_url: "b") }.to raise_error(Payments::InvalidKey)
  end

  it "closes the page when the stay was cancelled meanwhile" do
    stub_request(:post, StripeHelpers::SESSIONS_URL).to_return do
      Reservation.find(reservation.id).cancel!
      stripe_session
    end

    expect { checkout }.to raise_error(Payments::NotPayable)
    expect(ClosePaymentJob).to have_been_enqueued.with(payment).at_least(:once)
  end
end
