# Failed Sidekiq jobs: safe logs, real errors
module JobErrors
  def self.install(config)
    config.error_handlers.map! { |handler| without_arguments(handler, config) }
    config.server_middleware { |chain| chain.add Reporter }
  end

  # Job arguments may contain tokens
  def self.without_arguments(handler, config)
    lambda do |error, context, sidekiq_config = config|
      context = context.merge(job: context[:job].except("args")) if context[:job]
      handler.call(error, context.except(:jobstr), sidekiq_config)
    end
  end

  # Reports before Sidekiq wraps the error
  class Reporter
    include Sidekiq::ServerMiddleware

    def call(_instance, job, queue)
      yield
    rescue StandardError => error
      context = { job: job["wrapped"] || job["class"], job_id: job["jid"], queue: }
      Rails.error.report(error, handled: false, source: "job.sidekiq", context:)
      raise
    end
  end
end
