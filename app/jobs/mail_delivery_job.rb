class MailDeliveryJob < ActionMailer::MailDeliveryJob
  # Arguments contain invitation and reset tokens
  self.log_arguments = false
  self.enqueue_after_transaction_commit = true

  discard_on ActiveJob::DeserializationError
end
