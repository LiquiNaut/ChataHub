require "rails_helper"

RSpec.describe RecheckPaymentsJob, type: :job do
  include ActiveJob::TestHelper

  let(:old) { 2.hours.ago }

  def open_payment(**attributes)
    create(:payment, updated_at: old, **attributes)
  end

  it "asks again about old payments without a final answer" do
    enable_stripe
    verifying = open_payment(status: :verifying)
    pending = open_payment

    described_class.perform_now

    expect(ConfirmPaymentJob).to have_been_enqueued.twice
    [ verifying, pending ].each { |payment| expect(ConfirmPaymentJob).to have_been_enqueued.with(payment.provider_payment_id) }
  end

  it "leaves fresh, finished and never started payments alone" do
    enable_stripe
    create(:payment, status: :verifying)
    open_payment(status: :failed)
    create(:payment, :paid, updated_at: old)
    open_payment(provider_payment_id: nil)

    expect { described_class.perform_now }.not_to have_enqueued_job
  end

  it "frees a payment Stripe refused to check before" do
    enable_stripe
    payment = open_payment(status: :verifying)
    stub_session(payment, stripe_error(401))
    perform_enqueued_jobs { described_class.perform_now }
    expect(payment.reload).to be_verifying

    stub_session(payment, paid_session(payment))
    perform_enqueued_jobs { described_class.perform_now }
    expect(payment.reload).to be_paid
  end

  it "does nothing without Stripe" do
    open_payment(status: :verifying)

    expect { described_class.perform_now }.not_to have_enqueued_job
  end

  it "runs every morning before the reminders" do
    crons = YAML.load_file(Rails.root.join("config/schedule.yml")).to_h { |_, job| [ job["class"], job["cron"] ] }

    expect(crons).to include("RecheckPaymentsJob" => "0 8 * * * Europe/Bratislava", "PaymentReminderJob" => "0 9 * * * Europe/Bratislava")
  end
end
