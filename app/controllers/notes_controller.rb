class NotesController < ApplicationController
  include ShowsBoard

  def create
    note = current_user.notes.build(note_params)
    authorize note

    if note.save
      redirect_to board_path, notice: "Poznámka je na nástenke."
    else
      render_board(note:, status: :unprocessable_content)
    end
  end

  def update
    note = Note.find(params[:id])
    authorize note, :pin?
    note.update!(params.expect(note: :pinned))
    redirect_to board_path, notice: note.pinned? ? "Poznámka je pripnutá navrchu." : "Poznámka už nie je pripnutá."
  end

  def destroy
    note = Note.find(params[:id])
    authorize note
    note.destroy!
    redirect_to board_path, notice: "Poznámka je vymazaná."
  end

  private

  def note_params
    params.expect(note: policy(Note).pin? ? %i[body pinned] : %i[body])
  end
end
