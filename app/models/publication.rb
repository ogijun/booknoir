class Publication < ApplicationRecord
  has_many :publication_items, -> { order(:position, :id) }, dependent: :destroy

  attr_readonly :slug
  before_validation :assign_slug, on: :create
  validates :title, :slug, presence: true
  validates :title, length: { maximum: 200 }
  validates :description, length: { maximum: 2000 }

  scope :published, -> { where.not(published_at: nil) }

  def regenerate_url!
    with_lock do
      replacement = SecureRandom.alphanumeric(24)
      replacement = SecureRandom.alphanumeric(24) while replacement == slug

      # The slug is normally readonly. Only this explicit operation can rotate it.
      self.class.where(id: id).update_all(slug: replacement, updated_at: Time.current)
      reload
    end
  end

  def append_books!(book_ids)
    with_lock do
      remaining = book_ids.uniq - publication_items.pluck(:book_id)
      position = publication_items.maximum(:position).to_i
      remaining.each do |book_id|
        position += 1
        publication_items.create!(book_id: book_id, position: position)
      end
    end
  end

  def move_item!(item, direction)
    with_lock do
      ordered = publication_items.to_a
      index = ordered.index(item)
      return unless index

      target = index + direction
      return unless target.between?(0, ordered.length - 1)

      ordered[index], ordered[target] = ordered[target], ordered[index]
      ordered.each_with_index { |entry, offset| entry.update!(position: offset + 1) }
    end
  end

  private

  def assign_slug
    self.slug ||= SecureRandom.alphanumeric(24)
  end
end
