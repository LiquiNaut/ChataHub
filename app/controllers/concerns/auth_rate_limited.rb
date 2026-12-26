# Renders the form again with HTTP 429
module AuthRateLimited
  MESSAGE = "Príliš veľa pokusov. Skús to znova o pár minút.".freeze

  private

  # Guessing from many addresses counts too
  def account_key
    params.permit(user: :email).dig(:user, :email).to_s.strip.downcase
  end

  def render_rate_limited
    self.resource = resource_class.new
    flash.now[:alert] = MESSAGE
    render :new, status: :too_many_requests
  end
end
