class Book < ApplicationRecord
  has_many :authorships, -> { order(:position) }, dependent: :destroy
  has_many :authors, through: :authorships
  has_many :source_records, dependent: :destroy

  enum :status, { owned: "owned", wanted: "wanted", lent: "lent" }, validate: true
  enum :cover_status, { none: "none", official: "official", own: "own" }, prefix: true, validate: true

  validates :title, presence: true
  validates :isbn13, presence: true, uniqueness: true
  validate :valid_isbn13

  private

  def valid_isbn13
    errors.add(:isbn13, "は有効な ISBN-13 を入力してください") if isbn13.present? && Isbn.from_input(isbn13) != isbn13
  end
end
