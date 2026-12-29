require "rails_helper"
require "open3"

# Boots production in its own process
RSpec.describe "Production settings" do
  before { stub_const("MAIL", "c = ActionMailer::Base; puts [c.smtp_settings.slice(:port, :enable_starttls), c.default_url_options].to_json") }

  let(:settings) do
    { "APP_HOST" => "chata.example", "MAILER_SENDER" => "ChataHub <noreply@chata.example>",
      "SMTP_ADDRESS" => "smtp.example", "SMTP_USERNAME" => "user", "SMTP_PASSWORD" => "secret" }
  end

  def boot(env, code = MAIL)
    base = { "RAILS_ENV" => "production", "SECRET_KEY_BASE" => "x" * 64, "SECRET_KEY_BASE_DUMMY" => nil,
             "STRIPE_SECRET_KEY" => nil, "SMTP_PORT" => nil }
    Open3.capture2e(base.merge(env), "bin/rails", "runner", code, chdir: Rails.root.to_s)
  end

  it "sends encrypted and links to the real domain" do
    output, status = boot(settings)

    expect(status).to be_success, output
    expect(JSON.parse(output.lines.last)).to eq([
      { "port" => 587, "enable_starttls" => true }, { "host" => "chata.example", "protocol" => "https" }
    ])
  end

  it "accepts only HTTPS and our domain" do
    code = "c = Rails.application.config; puts [c.force_ssl, c.assume_ssl, c.hosts].to_json"
    output, = boot(settings, code)

    expect(JSON.parse(output.lines.last)).to eq([ true, true, [ "chata.example" ] ])
  end

  it "counts sign-in attempts in Redis, shared by all processes" do
    output, = boot(settings.merge("REDIS_URL" => "redis://cache.example:6380"), "puts Rails.cache.class; puts Rails.cache.redis.with(&:id)")

    expect(output.lines.last(2).map(&:strip)).to eq([ "ActiveSupport::Cache::RedisCacheStore", "redis://cache.example:6380" ])
  end

  it "does not boot without them and names what is missing" do
    output, status = boot(settings.merge("SMTP_PASSWORD" => ""))

    expect(status).not_to be_success
    expect(output).to include("Missing email settings: SMTP_PASSWORD")
  end
end
