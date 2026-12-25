class StayMailer < ApplicationMailer
  helper FormatHelper

  def added(reservation, person)
    mail_person reservation, person, "Ideš na chatu"
  end

  def cancelled(reservation, person, by)
    @by = by
    mail_person reservation, person, "Pobyt na chate je zrušený"
  end

  def upcoming(reservation, person)
    mail_person reservation, person, "Blíži sa pobyt na chate"
  end

  private

  def mail_person(reservation, person, subject)
    @reservation = reservation
    @person = person
    @names = [ reservation.user, *reservation.companions ].map(&:name)
    @names << I18n.t("reservations.guests", count: reservation.extra_guests_count).delete_prefix("+ ") if reservation.extra_guests_count.positive?
    mail to: person.email, subject: "#{subject} #{ApplicationController.helpers.format_stay(reservation.check_in, reservation.check_out)}"
  end
end
