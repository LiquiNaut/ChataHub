require "rails_helper"

RSpec.describe PaymentReminderJob, type: :job do
  include ActiveJob::TestHelper

  let!(:stay) { create(:reservation, check_in: Date.current, check_out: Date.current + 2) }

  before { enable_stripe }

  # Emails sent when the job runs that day
  def emails_on(date)
    clear_enqueued_jobs
    travel_to(date.in_time_zone + 9.hours) { described_class.perform_now }
    enqueued_jobs.map { |job| job["arguments"].second }
  end

  it "reminds exactly twice, the day after check-out and after the due date" do
    sent = (0..20).to_h { |day| [ day, emails_on(stay.check_in + day) ] }.reject { |_, emails| emails.empty? }

    expect(sent).to eq(3 => [ "due" ], 10 => [ "overdue" ])
  end

  it "sends one email when it runs twice a day" do
    expect(emails_on(stay.check_out + 1)).to eq([ "due" ])
    expect(emails_on(stay.check_out + 1)).to be_empty
  end

  it "catches up after an outage, without two emails at once" do
    expect(emails_on(stay.check_out + 4)).to eq([ "due" ])
    expect(emails_on(stay.due_on + 5)).to eq([ "overdue" ])

    late = create(:reservation, check_in: Date.current + 5)
    expect(emails_on(late.due_on + 3)).to eq([ "overdue" ])
    expect(emails_on(late.due_on + 4)).to be_empty
  end

  it "leaves paid, verifying, cancelled, no-show and blocked dates alone" do
    create(:payment, :paid, reservation: stay)
    create(:payment, status: :verifying, reservation: create(:reservation, check_in: Date.current))
    create(:reservation, status: :cancelled, check_in: Date.current)
    create(:reservation, status: :no_show, check_in: Date.current)
    create(:reservation, :block, check_in: Date.current)

    [ 3, 30 ].each { |day| expect(emails_on(Date.current + day)).to be_empty }
  end

  it "sends nothing with payments off" do
    enable_stripe(nil)

    [ 3, 30 ].each { |day| expect(emails_on(Date.current + day)).to be_empty }
  end

  it "is scheduled every morning, our time" do
    schedule = YAML.load_file(Rails.root.join("config/schedule.yml")).fetch("payment_reminders")

    expect(schedule["class"].constantize).to eq(described_class)
    expect(Fugit.parse_cron(schedule["cron"]).next_time(Time.utc(2027, 7, 1)).to_utc_time.iso8601).to eq("2027-07-01T07:00:00Z")
  end
end
