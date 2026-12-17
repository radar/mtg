# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "magic"

RSpec::Core::RakeTask.new(:spec)

task default: :spec

task :find_card, :name do |task, args|
  card = Magic::Oracle.new.find_card(args[:name])
  puts card.inspect
end

task :find_cards do
  oracle = Magic::Oracle.new
  $stdin.each_line do |line|
    name = line.strip
    next if name.empty?

    puts "=== #{name} ==="
    begin
      puts oracle.find_card(name).inspect
    rescue Magic::Oracle::CardNotFound
      puts "NOT FOUND"
    end
    puts
  end
end

task :search_cards, :fragment do |task, args|
  names = Magic::Oracle.new.search_cards(args[:fragment])
  puts names.inspect
end

desc "Roadmap L1: cards of a set with no lib/magic/cards/ file yet, grouped by blocking mechanic (see script/coverage.rb; run it directly for --lines/--cards)"
task :coverage, :set_code do |_task, args|
  set_code = args[:set_code] or abort "usage: rake coverage[<set code>]"
  ARGV.replace([set_code])
  load "script/coverage.rb"
end

desc "Roadmap L1b: whole-corpus parser coverage; rake parser_coverage[upkeep] splits one phase's \"At the beginning of\" gaps into effect families (script/parser_coverage.rb; --lines for examples)"
task :parser_coverage, :phase do |_task, args|
  ARGV.replace([args[:phase]].compact)
  load "script/parser_coverage.rb"
end

desc "% of Oracle cards CardParser::Coverage fully parses, plus gaps by mechanic (script/card_coverage.rb; run it directly for --set/--top/--lines/--mechanic/--csv; about a minute)"
task :card_coverage do
  ARGV.replace([])
  load "script/card_coverage.rb"
end

desc "Generate lib/magic/cards/<name>.rb from card text on stdin (see Magic::CardParser)"
task :parse_card do
  result = Magic::CardParser.parse($stdin.read.force_encoding(Encoding::UTF_8))
  path = "lib/magic/cards/#{Magic::CardGenerator.snake_name(result.name)}.rb"
  abort "Already exists: #{path}" if File.exist?(path)
  File.write(path, Magic::CardGenerator.generate(result))
  puts "Created #{path}"
end
