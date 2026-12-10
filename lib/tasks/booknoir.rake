namespace :booknoir do
  desc "Rebuild the catalog search index from saved books"
  task reindex: :environment do
    BookSearchIndex.rebuild
  end
end
