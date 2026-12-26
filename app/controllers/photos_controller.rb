class PhotosController < ApplicationController
  # Protects the disk, 6 GB an hour at most
  rate_limit to: 300, within: 1.hour, only: :create, by: -> { current_user.id }, with: -> { render_rate_limited }
  before_action :set_photo, only: %i[show image destroy]

  def index
    authorize Photo
    @seasons = Photo.distinct.pluck(:taken_on).map { |date| Season.new(date) }.uniq.sort_by(&:start).reverse
    @photos = album.includes(:user).to_a
  end

  def show
    ids = album.ids
    position = ids.index(@photo.id)
    @previous_id = ids[position - 1] if position&.positive?
    @next_id = ids[position + 1] if position
  end

  # Active Storage links work without signing in, this does not
  def image
    file = params[:size].in?(%w[thumb large]) ? @photo.image.variant(params[:size].to_sym).processed : @photo.image
    original = file == @photo.image
    expires_in 1.year, public: false, immutable: true
    send_data file.download, type: original ? file.content_type : "image/webp",
                             disposition: original ? :attachment : :inline, filename: @photo.image.filename.to_s
  end

  # One file per request, see upload_controller.js
  def create
    authorize Photo
    file = params.expect(photo: [ :image ])[:image]
    raise ActionController::BadRequest, "Not a file" unless file.respond_to?(:path)

    photo = Photos::UploadService.new(user: current_user, file:).call
    if photo.errors.empty?
      head :created
    else
      render json: { error: photo.errors.full_messages.first }, status: :unprocessable_content
    end
  end

  def destroy
    @photo.destroy!
    redirect_to photos_path(album: Season.parse(params[:album])&.key), notice: "Fotka je vymazaná."
  end

  private

  def render_rate_limited
    render json: { error: "Priveľa fotiek naraz, pokračuj o hodinu." }, status: :too_many_requests
  end

  def set_photo
    @photo = Photo.find(params[:id])
    authorize @photo, action_name == "destroy" ? :destroy? : :show?
  end

  def album
    @season = Season.parse(params[:album])
    @season ? Photo.newest.where(taken_on: @season.dates) : Photo.newest
  end
end
