SolidErrors.send_emails = true
SolidErrors.email_every_occurrence = false
SolidErrors.email_from = ENV.fetch("MAILER_SENDER", "ChataHub <noreply@chatahub.test>")
SolidErrors.email_subject = ->(error:, **) { "ChataHub – chyba: #{ErrorLabel.new(error.exception_class).title}" }
# Production uses SOLIDERRORS_EMAIL_TO
SolidErrors.email_to = "admin@chatahub.test" if Rails.env.development?
SolidErrors.destroy_after = 30.days
# JobErrors reports the real one
SolidErrors.ignored_errors = [ "Sidekiq::JobRetry::Handled" ]

# Postgres details quote the whole row
SolidErrors.recorded_message = lambda do |error:, **|
  error.is_a?(ActiveRecord::StatementInvalid) ? error.message.lines.first&.chomp : error.message
end
