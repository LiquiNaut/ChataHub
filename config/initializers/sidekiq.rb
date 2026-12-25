require Rails.root.join("lib/job_errors")

Sidekiq.configure_server { |config| JobErrors.install(config) }
