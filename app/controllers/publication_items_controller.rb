class PublicationItemsController < ApplicationController
  before_action :set_publication
  before_action :set_item, only: %i[ update destroy ]

  def create
    @publication.append_books!([ Book.find(params[:book_id]).id ])
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  def update
    case params[:direction]
    when "up"
      @publication.move_item!(@item, -1)
    when "down"
      @publication.move_item!(@item, 1)
    else
      @item.update!(params.expect(publication_item: [ :note ]))
    end
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  def destroy
    @item.destroy!
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  private

  def set_publication
    @publication = Publication.find(params[:publication_id])
  end

  def set_item
    @item = @publication.publication_items.find(params[:id])
  end
end
