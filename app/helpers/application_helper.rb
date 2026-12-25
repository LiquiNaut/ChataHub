module ApplicationHelper
  def app_version
    "v#{Rails.configuration.x.version}"
  end
end
