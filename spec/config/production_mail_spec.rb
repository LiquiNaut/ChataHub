require "rails_helper"
require "open3"

# Boots production in its own process
RSpec.describe "Production email settings" do
  let(:settings) do
    { "APP_HOST" => "chata.example", "MAILER_SENDER" => "ChataHub <noreply@chata.example>",
      "SMTP_ADDRESS" => "smtp.example", "SMTP_USERNAME" => "user", "SMTP_PASSWORD" => "secret" }
  end

  def boot(env)
    base = { "RAILS_ENV" => "production", "SECRET_KEY_BASE" => "x" * 64, "SECRET_KEY_BASE_DUMMY" => nil,
             "STRIPE_SECRET_KEY" => nil, "SMTP_PORT" => nil }
    code = "c = ActionMailer::Base; puts [c.smtp_settings.slice(:port, :enable_starttls), c.default_url_options].to_json"
    Open3.capture2e(base.merge(env), "bin/rails", "runner", code, chdir: Rails.root.to_s)
  end

  it "sends encrypted and links to the real domain" do
    output, status = boot(settings)

    expect(status).to be_success, output
    expect(JSON.parse(output.lines.last)).to eq([
      { "port" => 587, "enable_starttls" => true }, { "host" => "chata.example", "protocol" => "https" }
    ])
  end

  it "does not boot without them and names what is missing" do
    output, status = boot(settings.merge("SMTP_PASSWORD" => ""))

    expect(status).not_to be_success
    expect(output).to include("Missing email settings: SMTP_PASSWORD")
  end
end
