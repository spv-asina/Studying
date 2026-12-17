require 'csv'

def luminance(text)
  raise ArgumentError, "invalid colour: #{text}" unless text && text.match?(/\A#[0-9a-fA-F]{6}\z/)
  channels = [1, 3, 5].map do |offset|
    value = text[offset, 2].to_i(16) / 255.0
    value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055)**2.4
  end
  channels.zip([0.2126, 0.7152, 0.0722]).sum { |value, weight| value * weight }
end

begin
  raise ArgumentError, 'usage: ruby main.rb colours.csv report.csv' unless ARGV.length == 2
  source, destination = ARGV
  raise ArgumentError, 'report must be a separate file' if File.expand_path(source) == File.expand_path(destination)
  puts 'Contrast threshold (1..21):'
  threshold_text = STDIN.gets
  raise ArgumentError, 'threshold is missing' unless threshold_text
  threshold = Float(threshold_text.strip)
  raise ArgumentError, 'threshold must be finite and between 1 and 21' unless threshold.finite? && threshold.between?(1, 21)
  table = CSV.read(source, headers: true, encoding: 'UTF-8')
  raise ArgumentError, 'invalid header' unless table.headers == %w[name foreground background]
  results = []
  invalid = 0
  failed = 0
  table.each_with_index do |record, index|
    number = index + 2
    begin
      raise ArgumentError, 'expected three fields and a nonempty name' unless record.fields.length == 3 && record['name'] && !record['name'].empty?
      light, dark = [luminance(record['foreground']), luminance(record['background'])].sort.reverse
      ratio = (light + 0.05) / (dark + 0.05)
      status = ratio >= threshold ? 'PASS' : 'FAIL'
      results << [number, record['name'], format('%.6f', ratio), status]
      if status == 'FAIL'
        failed += 1
        puts "FAIL #{record['name']} contrast=#{format('%.6f', ratio)}"
      end
    rescue ArgumentError => error
      invalid += 1
      results << [number, record['name'], '', "ERROR #{error.message}"]
      puts "ERROR line=#{number} #{error.message}"
    end
  end
  CSV.open(destination, 'w', encoding: 'UTF-8', row_sep: "\n") do |output|
    output << %w[line name contrast status]
    results.each { |row| output << row }
  end
  puts "Pairs: #{table.length}"
  puts "Below threshold: #{failed}"
  puts "Invalid rows: #{invalid}"
  exit(invalid.zero? ? 0 : 2)
rescue StandardError => error
  warn "ERROR #{error.message}"
  exit 1
end
