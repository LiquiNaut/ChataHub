require "rails_helper"
require "sidekiq/job_retry"

RSpec.describe JobErrors do
  let(:log) { StringIO.new }
  let(:config) do
    Sidekiq::Config.new.tap do |config|
      config.logger = Sidekiq::Logger.new(log, formatter: Sidekiq::Logger::Formatters::Pretty.new)
    end
  end
  let(:job) do
    { "class" => "Sidekiq::ActiveJob::Wrapper", "wrapped" => "MailDeliveryJob", "queue" => "default",
      "jid" => "abc123", "args" => [ { "arguments" => [ "surovy-token" ] } ] }
  end

  before { described_class.install(config) }

  it "keeps job arguments out of the log" do
    config.handle_exception(Net::OpenTimeout.new("SMTP neodpovedá"), { context: "Job raised exception", job:, jobstr: job.to_json })

    expect(log.string).to include("SMTP neodpovedá", "MailDeliveryJob")
    expect(log.string).not_to include("surovy-token", "HANDLER THREW")
  end

  # Same order as in Sidekiq::Processor
  def run_failing_job
    Rails.application.executor.wrap(source: "job.sidekiq") do
      config.server_middleware.invoke(Object.new, job, "default") { raise Net::OpenTimeout, "SMTP neodpovedá" }
    rescue Net::OpenTimeout
      raise Sidekiq::JobRetry::Handled
    end
  rescue Sidekiq::JobRetry::Handled
    nil
  end

  it "records the real error instead of the Sidekiq wrapper" do
    run_failing_job

    error = SolidErrors::Error.sole
    occurrence = error.occurrences.sole
    expect(error).to have_attributes(exception_class: "Net::OpenTimeout", source: "job.sidekiq")
    expect(occurrence.context).to include("job" => "MailDeliveryJob", "job_id" => "abc123")
    expect(occurrence.attributes.to_s).not_to include("surovy-token")
  end
end
