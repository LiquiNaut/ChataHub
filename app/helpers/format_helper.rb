module FormatHelper
  # The only place cents become euros
  def format_money(cents)
    number_to_currency(cents.to_d / 100)
  end

  def format_stay(check_in, check_out)
    "#{l(check_in, format: stay_start_format(check_in, check_out))} – #{l(check_out, format: :stay)}"
  end

  # Same grouping as phone_controller.js
  def format_phone(phone)
    phone&.sub(/\A(\+42[01])(\d{3})(\d{3})(\d{3})\z/, '\1 \2 \3 \4')
  end

  private

  # Skip what the end date repeats
  def stay_start_format(check_in, check_out)
    return :stay if check_in.year != check_out.year
    return :stay_day_month if check_in.month != check_out.month

    :stay_day
  end
end
