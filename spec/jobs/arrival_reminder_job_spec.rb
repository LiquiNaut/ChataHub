require "rails_helper"

RSpec.describe ArrivalReminderJob, type: :job do
  include ActiveJob::TestHelper

  let(:check_in) { Date.current + 10 }
  let!(:stay) { create(:reservation, check_in:, companions: [ create(:user) ]) }

  # Emails sent when the job runs that day
  def emails_on(date)
    clear_enqueued_jobs
    travel_to(date.in_time_zone + 9.hours) { described_class.perform_now }
    enqueued_jobs.map { |job| job["arguments"].second }
  end

  it "reminds everyone going once, three days ahead" do
    sent = (0..12).to_h { |day| [ day, emails_on(Date.current + day) ] }.reject { |_, emails| emails.empty? }

    expect(sent).to eq(7 => %w[upcoming upcoming])
  end

  it "catches up on a late booking until the day before" do
    expect(emails_on(check_in)).to be_empty
    expect(emails_on(check_in - 1)).to eq(%w[upcoming upcoming])
  end

  it "leaves cancelled stays and blocked dates alone" do
    stay.cancel!
    create(:reservation, :block, check_in:)

    expect(emails_on(check_in - 3)).to be_empty
  end

  it "is scheduled every morning" do
    schedule = YAML.load_file(Rails.root.join("config/schedule.yml")).fetch("arrival_reminders")

    expect(schedule).to include("class" => described_class.name, "cron" => "0 9 * * * Europe/Bratislava")
  end
end
