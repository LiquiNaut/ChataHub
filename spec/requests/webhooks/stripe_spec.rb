require "rails_helper"

RSpec.describe "Stripe webhook", type: :request do
  let(:secret) { "whsec_test" }

  before { allow(Rails.configuration.x).to receive(:stripe_webhook_secret).and_return(secret) }

  def deliver(type: "checkout.session.completed", signed_with: "whsec_test", at: Time.current, body: nil)
    body ||= { id: "evt_1", object: "event", type:, data: { object: { id: "cs_test_1", object: "checkout.session" } } }.to_json
    signature = Stripe::Webhook::Signature.compute_signature(at, body, signed_with)
    header = Stripe::Webhook::Signature.generate_header(at, signature)
    post webhooks_stripe_path, params: body, headers: { "Content-Type" => "application/json", "Stripe-Signature" => header }
  end

  it "has a signed message confirmed in the background" do
    %w[checkout.session.completed checkout.session.expired].each do |type|
      expect { deliver(type:) }.to have_enqueued_job(ConfirmPaymentJob).with("cs_test_1")
      expect(response).to have_http_status(:ok)
    end
  end

  it "refuses a wrong, old or missing signature" do
    expect do
      deliver(signed_with: "whsec_other")
      expect(response).to have_http_status(:bad_request)

      deliver(at: 10.minutes.ago)
      expect(response).to have_http_status(:bad_request)

      post webhooks_stripe_path, params: "{}", headers: { "Content-Type" => "application/json" }
      expect(response).to have_http_status(:bad_request)
    end.not_to have_enqueued_job
  end

  it "ignores other events" do
    expect { deliver(type: "charge.refunded") }.not_to have_enqueued_job
    expect(response).to have_http_status(:ok)
  end

  context "without a secret" do
    let(:secret) { "" }

    it "accepts nothing, not even signed with an empty one" do
      expect { deliver(signed_with: "") }.not_to have_enqueued_job
      expect(response).to have_http_status(:service_unavailable)
    end
  end
end
