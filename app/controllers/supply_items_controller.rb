# Lives in a frame, "focus" keeps the keyboard in place
class SupplyItemsController < ApplicationController
  include ShowsBoard

  def create
    supply_item = current_user.supply_items.build(params.expect(supply_item: [ :name ]))
    authorize supply_item

    if supply_item.save
      redirect_to board_path(tab: "supplies", focus: "new")
    else
      render_board(supply_item:, tab: "supplies", status: :unprocessable_content)
    end
  end

  def update
    supply_item = SupplyItem.find(params[:id])
    authorize supply_item
    supply_item.update!(params.expect(supply_item: [ :done ]))
    redirect_to board_path(tab: "supplies", focus: supply_item.id)
  end

  def destroy
    supply_item = SupplyItem.find(params[:id])
    authorize supply_item
    supply_item.destroy!
    redirect_to board_path(tab: "supplies")
  end
end
