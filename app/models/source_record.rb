class SourceRecord < ApplicationRecord
  belongs_to :book
  enum :source, { openbd: "openbd", ndl: "ndl", manual: "manual" }, validate: true
  validates :attribution, presence: true
end
