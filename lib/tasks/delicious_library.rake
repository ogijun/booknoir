namespace :booknoir do
  namespace :import do
    # PATH= は rake がシェルの PATH を上書きしてしまうので使わない。
    desc "Import a read-only copy of a Delicious Library 3 database (LIBRARY=...)"
    task delicious: :environment do
      path = ENV["LIBRARY"]
      abort "Specify the database file with LIBRARY=..." if path.blank?

      counts = DeliciousLibrary::Importer.new(DeliciousLibrary::Reader.new(path)).call
      omitted_titles = counts.delete(:missing_isbn_titles)
      puts "作成=#{counts.fetch(:created)} 既存=#{counts.fetch(:existing)} ISBNなし=#{counts.fetch(:missing_isbn)} 本以外=#{counts.fetch(:excluded)}"
      if omitted_titles.any?
        puts "ISBNなしの書名（最大#{DeliciousLibrary::Importer::TITLE_SAMPLE_SIZE}件）"
        omitted_titles.each { |title| puts "  #{title.inspect}" }
      end
    end
  end
end
