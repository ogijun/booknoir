class Tagging < ApplicationRecord
  belongs_to :tag
  belongs_to :book

  validates :book_id, uniqueness: { scope: :tag_id }
end
