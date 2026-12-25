# Our UI over solid_errors data
class ErrorsController < ApplicationController
  LIMIT = 100

  before_action -> { authorize :error }

  def index
    @resolved = params[:scope] == "resolved"
    scope = @resolved ? SolidErrors::Error.resolved : SolidErrors::Error.unresolved
    @errors = scope.joins(:occurrences).group(:id)
                   .select("solid_errors.*, COUNT(*) AS occurrences_count, MAX(solid_errors_occurrences.created_at) AS last_seen_at")
                   .order("last_seen_at DESC").limit(LIMIT)
  end

  def show
    @error = SolidErrors::Error.find(params[:id])
    @occurrences = @error.occurrences.order(:created_at)
  end

  def resolve
    SolidErrors::Error.find(params[:id]).update!(resolved_at: Time.current)
    redirect_to errors_path, notice: "Chyba je označená ako vyriešená."
  end

  def resolve_selected
    ids = params.permit(ids: [])[:ids]
    count = SolidErrors::Error.unresolved.where(id: ids).update_all(resolved_at: Time.current, updated_at: Time.current)
    redirect_to errors_path, count.zero? ? { alert: "Nie je vybraná žiadna chyba." } : { notice: "Označené ako vyriešené: #{count}." }
  end
end
