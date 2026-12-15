namespace :booknoir do
  namespace :import do
    desc "Import a read-only copy of a Delicious Library 3 database (PATH=...)"
    task delicious: :environment do
      path = ENV["PATH_TO_LIBRARY"] || ARGV.find { |arg| arg.start_with?("PATH=") }&.delete_prefix("PATH=")
      path ||= ENV["PATH"] if ENV["PATH"] && File.file?(ENV["PATH"])
      abort "Specify PATH_TO_LIBRARY or pass PATH=... after the task name" if path.blank?

      counts = DeliciousLibrary::Importer.new(DeliciousLibrary::Reader.new(path)).call
      puts counts.map { |key, count| "#{key}=#{count}" }.join(" ")
    end
  end
end
