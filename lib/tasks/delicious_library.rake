namespace :booknoir do
  namespace :import do
    desc "Import a read-only copy of a Delicious Library 3 database (PATH=...)"
    task delicious: :environment do
      path = ENV["PATH_TO_LIBRARY"] || ARGV.find { |arg| arg.start_with?("PATH=") }&.delete_prefix("PATH=")
      path ||= ENV["PATH"] if ENV["PATH"] && File.file?(ENV["PATH"])
      abort "Specify PATH_TO_LIBRARY or pass PATH=... after the task name" if path.blank?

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
