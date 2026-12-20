class CoverAsset < ApplicationRecord
  THUMB = { format: :webp, resize_to_limit: [ 320, 480 ] }.freeze

  belongs_to :book
  has_one_attached :image do |attachable|
    attachable.variant :thumb, **THUMB
  end

  enum :kind, { own: "own", delicious_library: "delicious_library" }, validate: true
  validates :book_id, uniqueness: true
  validates :width, :height, numericality: { only_integer: true, greater_than: 0 }
  validate :public_only_for_own
  validate :image_required

  after_save :sync_book_status, if: :saved_change_to_kind?
  after_destroy :clear_book_status

  def publicly_visible?
    own? && public? && image.attached?
  end

  private

  def public_only_for_own
    errors.add(:public, "は自分で設定した表紙に限ります") if public? && !own?
  end

  def image_required
    errors.add(:image, "を添付してください") unless image.attached?
  end

  def sync_book_status
    book.update!(cover_status: own? ? :own : :official)
  end

  def clear_book_status
    book.update!(cover_status: :none) unless destroyed_by_association || book.destroyed?
  end
end
