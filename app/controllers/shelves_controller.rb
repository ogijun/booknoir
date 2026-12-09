class ShelvesController < ApplicationController
  before_action :set_shelf, only: %i[ edit update destroy ]

  def index
    @shelves = Shelf.order(:position, :id)
  end

  def new
    @shelf = Shelf.new(position: Shelf.maximum(:position).to_i + 1)
  end

  def create
    @shelf = Shelf.new(shelf_params)
    if @shelf.save
      redirect_to shelves_path, status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @shelf.update(shelf_params)
      redirect_to shelves_path, status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @shelf.destroy!
    redirect_to shelves_path, status: :see_other
  end

  private

  def set_shelf
    @shelf = Shelf.find(params[:id])
  end

  def shelf_params
    params.expect(shelf: %i[ name description position ])
  end
end
