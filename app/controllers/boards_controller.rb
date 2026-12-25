class BoardsController < ApplicationController
  include ShowsBoard

  def show
    authorize :board
    render_board
  end
end
