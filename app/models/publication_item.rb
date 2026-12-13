class PublicationItem < ApplicationRecord
  belongs_to :publication, touch: true
  belongs_to :book
  validates :note, length: { maximum: 1000 }
  validates :book_id, uniqueness: { scope: :publication_id }
end
