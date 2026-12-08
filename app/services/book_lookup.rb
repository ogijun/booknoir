module BookLookup
  SOURCES = [ Openbd, NdlSearch ].freeze

  def self.call(isbn13)
    Book.find_by(isbn13: isbn13) || SOURCES.lazy.filter_map { |source| source.lookup(isbn13) }.first
  end
end
