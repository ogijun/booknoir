namespace :booknoir do
  namespace :import do
    desc "Import covers from a read-only Delicious Library 3 database (LIBRARY=...)"
    task delicious_covers: :environment do
      path = ENV["LIBRARY"]
      abort "Specify LIBRARY=..." if path.blank?

      counts = Rails.application.executor.wrap do
        DeliciousLibrary::CoverImporter.new(DeliciousLibrary::Reader.new(path)).call
      end
      puts counts.map { |key, count| "#{key}=#{count}" }.join(" ")
    end
  end
end
