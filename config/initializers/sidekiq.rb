Sidekiq.configure_server do |config|
  # Job arguments may contain tokens
  config.error_handlers.map! do |handler|
    lambda do |error, context, sidekiq_config = config|
      context = context.merge(job: context[:job].except("args")) if context[:job]
      handler.call(error, context.except(:jobstr), sidekiq_config)
    end
  end
end
