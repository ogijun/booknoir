class Session < ApplicationRecord
  LIFETIME = 30.days

  belongs_to :user

  scope :expired, -> { where(created_at: ..LIFETIME.ago) }

  def self.resume(id)
    return unless id
    record = find_by(id: id)
    return unless record
    return record if record.created_at > LIFETIME.ago

    expired.where(id: id).delete_all
    nil
  end
end
