# Slovak title and advice for an error class
class ErrorLabel
  # Subclasses take the closest entry
  KEYS = {
    "Payments::Unavailable" => :stripe_unavailable,
    "Payments::Rejected" => :stripe_rejected,
    "Payments::InvalidKey" => :stripe_key,
    "Payments::NotPayable" => :not_payable,
    "Payments::NeedsAttention" => :payment_attention,
    "Weather::Unavailable" => :weather_unavailable,
    "Weather::Rejected" => :weather_rejected,
    "Net::SMTPError" => :mail,
    "Timeout::Error" => :network,
    "SocketError" => :network,
    "OpenSSL::SSL::SSLError" => :network,
    "Errno::ECONNREFUSED" => :network,
    "Errno::ECONNRESET" => :network,
    "Errno::EHOSTUNREACH" => :network,
    "RedisClient::Error" => :redis,
    "Redis::BaseError" => :redis,
    "ActiveRecord::ConnectionNotEstablished" => :database_down,
    "ActiveRecord::ConnectionFailed" => :database_down,
    "ActiveRecord::NoDatabaseError" => :database_down,
    "ActiveRecord::StatementInvalid" => :database_refused,
    "ActiveRecord::RecordInvalid" => :not_saved,
    "ActiveRecord::RecordNotSaved" => :not_saved,
    "ActiveRecord::RecordNotDestroyed" => :not_saved,
    "ActionView::Template::Error" => :code,
    "NameError" => :code,
    "ArgumentError" => :code,
    "TypeError" => :code,
    "IndexError" => :code,
    "FrozenError" => :code,
    "ZeroDivisionError" => :code,
    "ScriptError" => :code
  }.freeze

  attr_reader :key

  def initialize(class_name)
    @key = lineage(class_name).filter_map { |name| KEYS[name] }.first || :unknown
  end

  def title = I18n.t("title", scope:)
  def advice = I18n.t("advice", scope:)

  private

  def scope = "errors.labels.#{key}"

  # Class may be gone from the code
  def lineage(class_name)
    error_class = class_name.safe_constantize
    error_class.is_a?(Class) ? error_class.ancestors.map(&:name) : [ class_name ]
  end
end
