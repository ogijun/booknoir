class Tag < ApplicationRecord
  has_many :taggings, dependent: :destroy
  has_many :books, through: :taggings

  normalizes :name, with: ->(name) { name.unicode_normalize(:nfkc).strip }
  validates :name, presence: true, uniqueness: true
end
