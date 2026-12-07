class Book < ApplicationRecord
  has_many :authorships, -> { order(:position) }, dependent: :destroy
  has_many :authors, through: :authorships
  has_many :source_records, dependent: :destroy

  enum :status, { owned: "owned", wanted: "wanted", lent: "lent" }, validate: true
  enum :cover_status, { none: "none", official: "official", own: "own" }, prefix: true, validate: true

  validates :title, presence: true
  validates :isbn13, presence: true, uniqueness: true
  validates :pages, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :valid_isbn13

  def replace_authors!(input)
    names = input.lines.map(&:strip).reject(&:blank?).uniq
    existing = authorships.includes(:author).to_a
    return if names == existing.map { |authorship| authorship.author.name }

    by_name = existing.index_by { |authorship| authorship.author.name }
    authorships.destroy_all
    names.each_with_index do |name, position|
      prior = by_name[name]
      author = prior&.author || Author.find_or_create_by!(name: name)
      authorships.create!(author: author, position: position, role: prior&.role)
    end
  end

  private

  def valid_isbn13
    errors.add(:isbn13, "は有効な ISBN-13 を入力してください") if isbn13.present? && Isbn.from_input(isbn13) != isbn13
  end
end
