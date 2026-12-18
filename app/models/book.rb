class Book < ApplicationRecord
  has_many :authorships, -> { order(:position) }, dependent: :destroy
  has_many :authors, through: :authorships
  has_many :source_records, dependent: :destroy
  has_one :cover_asset, dependent: :destroy

  has_many :shelvings, dependent: :destroy
  has_many :shelves, through: :shelvings
  has_many :taggings, dependent: :destroy
  has_many :tags, through: :taggings
  has_many :publication_items, dependent: :destroy

  enum :status, { owned: "owned", wanted: "wanted", lent: "lent" }, validate: true
  enum :cover_status, { none: "none", official: "official", own: "own" }, prefix: true, validate: true

  validates :title, presence: true
  validates :isbn13, presence: true, uniqueness: true
  validates :pages, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :valid_isbn13

  after_save -> { BookSearchIndex.refresh(self) }
  after_destroy -> { BookSearchIndex.remove(self) }

  def replace_authors!(input, readings: {})
    names = input.lines.map { |line| AuthorName.normalize(line) }.reject(&:blank?).uniq
    existing = authorships.includes(:author).to_a
    return if names == existing.map { |authorship| authorship.author.name }

    self.class.transaction do
      by_name = existing.index_by { |authorship| authorship.author.name }
      authorships.destroy_all
      names.each_with_index do |name, position|
        prior = by_name[name]
        author = prior&.author || Author.find_or_create_by!(name: name)
        author.update!(name_kana: readings[name]) if author.name_kana.blank? && readings[name].present?
        authorships.create!(author: author, position: position, role: prior&.role)
      end
      BookSearchIndex.refresh(self)
    end
  end

  def replace_tags!(input)
    names = input.unicode_normalize(:nfkc).split(",").map(&:strip).reject(&:blank?).uniq
    self.class.transaction do
      previous_ids = tag_ids
      selected = names.map { |name| Tag.find_or_create_by!(name: name) }
      self.tags = selected
      removed_ids = previous_ids - selected.map(&:id)
      Tag.where(id: removed_ids).where.not(id: Tagging.select(:tag_id)).delete_all unless removed_ids.empty?
    end
  end

  def replace_shelves!(ids)
    selected = Shelf.where(id: ids).pluck(:id)
    shelvings.where.not(shelf_id: selected).destroy_all
    (selected - shelvings.pluck(:shelf_id)).each do |id|
      position = Shelving.where(shelf_id: id).maximum(:position).to_i + 1
      shelvings.create!(shelf_id: id, position: position)
    end
  end

  def publication_label
    return published_on.iso8601 if published_on

    if (match = published_text.to_s.match(/\A(\d{4})(?:[-.\/]?)(0?[1-9]|1[0-2])\z/))
      "#{match[1]}-#{match[2].rjust(2, "0")}"
    else
      published_text
    end
  end

  private

  def valid_isbn13
    errors.add(:isbn13, "は有効な ISBN-13 を入力してください") if isbn13.present? && Isbn.from_input(isbn13) != isbn13
  end
end
