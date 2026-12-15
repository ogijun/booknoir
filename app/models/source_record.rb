class SourceRecord < ApplicationRecord
  belongs_to :book
  enum :source, { openbd: "openbd", ndl: "ndl", manual: "manual", delicious_library: "delicious_library" }, validate: true
  validates :attribution, presence: true
end
