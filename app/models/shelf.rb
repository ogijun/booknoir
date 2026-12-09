class Shelf < ApplicationRecord
  has_many :shelvings, -> { order(:position, :id) }, dependent: :destroy
  has_many :books, through: :shelvings

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, uniqueness: true
  validates :position, numericality: { only_integer: true }
end
