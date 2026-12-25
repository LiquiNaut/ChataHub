module ErrorsHelper
  def error_label(error)
    ErrorLabel.new(error.exception_class)
  end

  def error_severity_badge(error)
    ui_badge t("errors.severities.#{error.severity}"), tone: { "error" => :danger, "warning" => :unpaid }.fetch(error.severity, :neutral)
  end

  # Controller action, job or the reporting library
  def error_origin(error, occurrence)
    context = occurrence&.context || {}
    context["controller"] || context["job"] || error.source
  end
end
