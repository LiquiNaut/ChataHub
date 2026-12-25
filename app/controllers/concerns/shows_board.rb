# Failed forms render the whole board again
module ShowsBoard
  extend ActiveSupport::Concern

  included do
    # Somebody else was faster
    rescue_from ActiveRecord::RecordNotFound, with: -> { redirect_to board_path }
  end

  private

  def render_board(note: Note.new, supply_item: SupplyItem.new, tab: params[:tab], status: :ok)
    @note = note
    @supply_item = supply_item
    @tab = tab == "supplies" ? "supplies" : "notes"
    @notes = Note.on_board.includes(:user)
    @supply_items = SupplyItem.on_board.includes(:user)
    render "boards/show", status:
  end
end
