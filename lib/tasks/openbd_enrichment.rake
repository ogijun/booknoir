namespace :booknoir do
  namespace :import do
    desc "Fill empty fields on imported books using openBD in batches"
    task enrich: :environment do
      counts = OpenbdEnrichment.call
      puts counts.map { |key, count| "#{key}=#{count}" }.join(" ")
      abort "openBD enrichment did not complete for every book" if counts.fetch(:failed).positive?
    end
  end
end
