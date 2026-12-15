namespace :booknoir do
  namespace :import do
    desc "Fill empty fields on imported books using openBD in batches"
    task enrich: :environment do
      counts = OpenbdEnrichment.call
      puts counts.map { |key, count| "#{key}=#{count}" }.join(" ")
    end
  end
end
