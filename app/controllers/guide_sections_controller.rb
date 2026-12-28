class GuideSectionsController < ApplicationController
  before_action -> { authorize GuideSection }
  before_action :set_section, only: %i[edit update destroy]

  def index
    @sections = GuideSection.order(:id)
  end

  def new
    @section = GuideSection.new(title: params[:title].to_s.first(60))
  end

  def edit
  end

  def create
    @section = GuideSection.new(section_params)
    save_or_render :new
  end

  def update
    @section.assign_attributes(section_params)
    save_or_render :edit
  end

  def destroy
    @section.destroy!
    redirect_to guide_sections_path, notice: "Časť je odstránená."
  end

  private

  def set_section
    @section = GuideSection.find(params[:id])
  end

  def save_or_render(form)
    if @section.save
      redirect_to guide_sections_path, notice: "Uložené."
    else
      render form, status: :unprocessable_content
    end
  end

  def section_params
    params.expect(guide_section: %i[title body])
  end
end
