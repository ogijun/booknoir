class SourceRecord < ApplicationRecord
  belongs_to :book, touch: true
  enum :source, { openbd: "openbd", ndl: "ndl", manual: "manual" }, validate: true
  validates :attribution, presence: true
end
