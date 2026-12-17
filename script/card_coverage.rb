# frozen_string_literal: true

# Repeatable measure of how many Oracle cards Magic::CardParser can fully parse, using
# Magic::CardParser::Coverage (every rules line checked, not just the first failure).
#
#   bundle exec ruby script/card_coverage.rb                  # headline % plus gaps by mechanic
#   bundle exec ruby script/card_coverage.rb --set mh3        # one set (Scryfall set code)
#   bundle exec ruby script/card_coverage.rb --data PATH      # other jsonl (default newest data/oracle-cards-*.jsonl)
#   bundle exec ruby script/card_coverage.rb --top 50         # show 50 mechanics (default 70)
#   bundle exec ruby script/card_coverage.rb --lines          # two example lines per mechanic
#   bundle exec ruby script/card_coverage.rb --mechanic Cascade --lines   # all lines for one mechanic
#   bundle exec ruby script/card_coverage.rb --csv tmp/gaps.tsv           # every unsupported line (tab separated)
#
# Terms:
#   fully parseable  card whose every rules line is understood (vanilla cards count: no lines)
#   lines            unsupported lines in that mechanic bucket
#   cards            cards with at least one such line
#   sole             cards whose only blocking mechanic is this one, so fixing it unlocks them
#
# Mechanic buckets are regexes (first match wins), so counts are approximate; a line landing
# in "Other" means a regex is missing here. Add one to MECHANICS to split it out.

require "bundler/setup"
require "json"
require "forwardable" # lib/magic/triggered_ability.rb uses it without requiring it (pry loads it in specs)
require_relative "../lib/magic"

# Ordered: specific before general. Matched against the lowercased, reminder-text-free line.
MECHANICS = [
  ["P/T with * (characteristic-defining or unparsed '*/*' line)", %r{\A[\d+*-]*\*[\d+*-]*/[\d+*-]+\z|\A\*/|power and toughness are each equal|power is equal|toughness is equal}],
  ["Landwalk", /\A(\w+walk)\b/],
  ["As-enters choice (creature type/color/opponent)", /\Aas ~ enters.*choose/],
  ["Untap restrictions", /(doesn't|don't|can't) untap|choose not to untap/],
  ["Attack/block restrictions & requirements", /\bcan't (attack|block|be blocked)|\bmust (attack|be blocked|block)|can block an additional|can be blocked only/],
  ["Commander/companion/draft/conspiracy/Alchemy/Un-set rules", /commander|companion|opening hand|\bdraft\b|hidden agenda|start your engines|\bprepared\b|doctor's|job select|for mirrodin|living metal|double team|\blearn\b|\bspellbook\b|\brebalanced|conjure|seek /],
  ["Top-of-library / revealed-hand permissions", /top card of your library (any time|revealed)|play with the top card|look at the top card of your library any time/],
  ["Cascade/Discover", /\A(cascade|discover \d)/],
  ["Flashback/Escape/Disturb/Jump-start", /\A(flashback|escape|disturb|jump-start|retrace|unearth|embalm|eternalize|aftermath)\b/],
  ["Kicker/Multikicker/Buyback/Replicate", /\A(kicker|multikicker|buyback|replicate|entwine|escalate|spree|bargain|offspring|gift)\b/],
  ["Cycling/Landcycling/Channel", /\A(\w+cycling|channel|transmute|forecast)\b/],
  ["Equip/Reconfigure/Fortify/Crew/Station", /\A(equip|reconfigure|fortify|crew|station|saddle|bestow|living weapon)\b/],
  ["Morph/Disguise/Manifest/Cloak", /\b(morph|megamorph|disguise|manifest|cloak)\b/],
  ["Ward/Protection/Hexproof/Shroud", /\A(ward|protection|hexproof|shroud)\b/],
  ["Prowess/Magecraft/Storm/Cast triggers", /\A(prowess|storm|magecraft|casualty|cipher|rebound|conspire|demonstrate)\b|whenever you cast or copy|whenever you cast/],
  ["Evolve/Proliferate/Counters (+1/+1, other)", /\A(evolve|proliferate|modular|graft|outlast|adapt|monstrosity|bolster|support|renown|fabricate|riot|undying|persist|amass|backup|training|mentor|unleash|reinforce|tribute|afflict)\b|proliferate|counters? (on|from)/],
  ["Landfall/Domain/Land-matters", /\blandfall\b|\bdomain\b|play(ing)? (an? )?(additional )?land|land enters/],
  ["Planeswalker loyalty abilities", /\A[+−-]?(\d+|x): |\A0: /],
  ["Saga/Class/Room/Case/Attraction", /\A(i|ii|iii|iv|v|vi)+\b.*—|\blevel \d|\bunlock\b|\bsolve\b|\bvisit\b/],
  ["Token creation", /\bcreate\b.*\btokens?\b|\bcreate an?\b/],
  ["Modal (choose one/two/...)", /\A(choose|•)|\bchoose (one|two|three|up to)/],
  ["Combat keywords (menace, flying, trample, ...)", /\A(flying|first strike|double strike|deathtouch|haste|hexproof|indestructible|lifelink|menace|reach|trample|vigilance|defender|flash|fear|intimidate|skulk|shadow|horsemanship|infect|wither|toxic|annihilator|bushido|exalted|battle cry|flanking|provoke|rampage|banding|melee|dethrone|myriad|ninjutsu|enlist|decayed|afterlife|extort|ravenous|exploit|soulbond|miracle|suspend|vanishing|fading|cumulative upkeep|echo|dash|evoke|emerge|prototype|overload|surge|spectacle|madness|delve|convoke|improvise|affinity|undaunted|assist|split second|cleave|foretell|plot|squad|more than meets the eye|craft|connive|read ahead|compleated|ascend|daybound|nightbound|decayed|hideaway|devoid|changeling|partner|companion|bloodthirst|haunt|ripple|fuse|amplify|soulshift|splice|sunburst|replicate|totem armor|umbra armor)\b/],
  ["Attack/block triggers", /\bwhenever .*(attacks|blocks|is blocked|deals combat damage|becomes blocked|attack)\b/],
  ["Dies/leaves/ETB triggers", /\b(when|whenever) .*(dies|enters|leaves the battlefield|is put into a graveyard|you sacrifice|sacrificed)\b/, :trigger],
  ["Upkeep/draw/main/end step triggers", /\Aat the beginning of/],
  ["Activated abilities with tap/sacrifice cost", /\A.*(\{t\}|sacrifice [^:]*|\{[wubrgcx0-9\/]+\}[^:]*):/, :activated],
  ["Static: cost reduction / tax", /\b(cost \{?\w+\}? (less|more)|costs? (\d|\{)[^.]* (less|more) to (cast|activate))\b/],
  ["Static: P/T anthem or 'get +N/+N'", /\b(get|gets|have|has) [+−-]\d+\/[+−-]\d+|\bcreatures you control (get|have)\b/],
  ["Replacement effects (instead / enters with)", /\binstead\b|\benters (the battlefield )?(tapped|with)\b|\bif .* would\b/],
  ["Draw/discard/mill/scry/surveil", /\b(draw|discard|mill|scry|surveil|explore|connive|loot)\b/],
  ["Damage / destroy / exile / bounce removal", /\b(deals? \S+ damage|destroy|exile|return .* to (its|their) owner|counter target)\b/],
  ["Life gain/loss", /\b(gain|lose|pay) \S+ life\b/],
  ["Mana production", /\badd (\{|one|two|three|an amount)/],
  ["Search library/tutor", /\bsearch your library\b/],
  ["Copy effects", /\bcopy\b|\bcopies\b/],
  ["Control change / Aura / enchant", /\A(enchant|gain control)\b|\bgain control\b/],
  ["Voting/Initiative/Monarch/Dungeon/Day-night", /\b(vote|initiative|monarch|venture|dungeon|the ring|day|night)\b/]
].freeze

OTHER = "Other (no mechanic regex)"

# What an ability does, first match wins. Used to split the two biggest buckets.
EFFECTS = [
  ["add mana", /\badd (\{|one|two|three|an amount|x )/],
  ["regenerate / prevent / protect", /\bregenerate\b|\bprevent\b|\bprotection from\b|\bindestructible\b|\bhexproof\b/],
  ["animate (becomes a creature)", /\bbecomes? (a|an|the|\d)\b.*\b(creature|artifact|land)\b|\bbecomes? the creature type\b/],
  ["pump / P-T change", /\b(gets?|get) [+-]\d+\/[+-]\d+|\bgets? [+-]x\/|\bhas base power\b/],
  ["grant keyword / ability", /\b(gains?|have|has) (\w+ ){0,3}(flying|first strike|double strike|deathtouch|haste|lifelink|menace|reach|trample|vigilance|fear|intimidate|shadow|hexproof|indestructible|[\w ]+walk|"|protection)/],
  ["damage", /\bdeals? (\d+|x|that much|damage)\b|\bdamage equal to\b|\bfights?\b/],
  ["destroy / exile / sacrifice target", /\b(destroy|exile|sacrifice|counter) (target|all|each|up to|another|a |an |that|it)\b|\bdestroys?\b/],
  ["bounce / return to hand or battlefield", /\breturn\b.*\b(to (its|their|your) owner's hand|to your hand|to the battlefield|onto the battlefield)|\bput\b.*\bonto the battlefield\b/],
  ["tap / untap / control", /\b(tap|untap) (target|all|each|up to)|\bgain control\b|\bdoesn't untap\b/],
  ["draw / loot / scry / surveil / mill / look at top", /\b(draw|scry|surveil|mill|loot|explore|connive|investigate|look at the top|reveal the top|exile the top|discard)\b/],
  ["counters", /\bcounters?\b|\bproliferate\b|\bamass\b|\bbolster\b|\bsupport\b|\bincubate\b|\bmonstrosity\b|\bevolve\b/],
  ["create token", /\bcreate\b/],
  ["life gain / loss", /\b(gain|lose|loses|pay) (\d+|x|that much|life)\b|\blife equal to\b/],
  ["search library", /\bsearch\b/],
  ["copy", /\bcopy\b|\bcopies\b/],
  ["Ring/dungeon/initiative/monarch/day-night", /\b(the ring|venture|initiative|monarch|day|night)\b/]
].freeze

def effect_for(text)
  down = text.downcase
  EFFECTS.find { |_, re| re.match?(down) }&.first || "other effect"
end

# "{T}, Sacrifice ~: Draw a card." -> ["{T}, Sacrifice ~", "Draw a card."]
def split_activated(line)
  cost, effect = line.split(/:\s/, 2)
  effect ? [cost, effect] : [line, line]
end

TRIGGER_EVENTS = [
  ["~ enters", /\A(?:[\w' -]+ — )?(when|whenever) ~ enters\b/],
  ["~ or another X enters", /\A(?:[\w' -]+ — )?(when|whenever) ~ or another .* enters/],
  ["~ dies", /\A(?:[\w' -]+ — )?(when|whenever) ~ dies|is put into a graveyard from the battlefield/],
  ["~ dies or leaves / enters-or-leaves", /\A(?:[\w' -]+ — )?(when|whenever) ~ (enters or|leaves|dies or)/],
  ["another creature enters", /\b(when|whenever) (another|a|an|one or more) .*(creature|token|permanent|artifact|enchantment|land|\w+) .*enters/],
  ["another creature dies", /\b(when|whenever) (another|a|an|one or more) .*dies|puts? .* into (a|your|their) graveyard/],
  ["enchanted/equipped permanent dies or leaves", /\b(when|whenever) (enchanted|equipped|fortified) .*(dies|leaves|is put)/],
  ["sacrifice triggers", /\bsacrifices?\b.*\b(when|whenever)|\b(when|whenever) you sacrifice/]
].freeze

def trigger_event_for(line)
  down = line.downcase
  TRIGGER_EVENTS.find { |_, re| re.match?(down) }&.first || "other leave/enter"
end

def mechanic_for(line)
  down = line.downcase
  label, _, split = MECHANICS.find { |_, re, _| re.match?(down) }
  return OTHER unless label

  case split
  when :activated
    _cost, effect = split_activated(line)
    "Activated: #{effect_for(effect)}"
  when :trigger
    effect = line.split(/, /, 2).last
    "Trigger #{trigger_event_for(line)}: #{effect_for(effect)}"
  else
    label
  end
end

def card_text(card)
  faces = card["card_faces"]&.select { _1["type_line"] } || []
  faces = [card] if faces.empty?
  faces.map { |face|
    cost = face["mana_cost"].to_s
    lines = ["#{face['name']}#{cost.empty? ? '' : " #{cost}"}", face["type_line"].to_s]
    lines.concat(face["oracle_text"].to_s.lines.map(&:strip).reject(&:empty?))
    lines << "#{face['power']}/#{face['toughness']}" if face["power"]
    lines << "Loyalty: #{face['loyalty']}" if face["loyalty"]
    lines.join("\n")
  }.join("\n----\n")
end

def option(name) = (i = ARGV.index(name)) && ARGV[i + 1]

set_code = option("--set")
top = (option("--top") || 70).to_i
only_mechanic = option("--mechanic")
csv_path = option("--csv")
show_lines = ARGV.include?("--lines")

# Magic::Oracle reads whichever data/*.jsonl sorts first (currently the small mh3.jsonl), so read the
# full dump directly: newest data/oracle-cards-*.jsonl, or --data PATH.
data_path = option("--data") || Dir[File.expand_path("../data/oracle-cards-*.jsonl", __dir__)].max or abort "no data/oracle-cards-*.jsonl"
cards = File.foreach(data_path).map { JSON.parse(_1) }
cards = cards.select { _1["set"] == set_code.downcase } if set_code
cards = cards.reject { _1["layout"].to_s.match?(/token|emblem|art_series|vanguard|scheme|planar|double_faced_token/) || _1["type_line"].to_s.start_with?("Basic Land") }
cards = cards.uniq { _1["name"] }

total = fully = errored = 0
stats = Hash.new { |h, k| h[k] = { lines: 0, cards: 0, sole: 0, examples: [], reasons: Hash.new(0) } }
rows = []
by_unsupported_count = Hash.new(0)
crash_reasons = Hash.new(0)

cards.each do |card|
  total += 1
  report = begin
    Magic::CardParser::Coverage.check(card_text(card))
  rescue StandardError => e
    errored += 1
    crash_reasons["#{e.class}: #{e.message[0, 70]}"] += 1
    nil
  end
  next unless report

  if report.supported?
    fully += 1
    next
  end

  by_unsupported_count[[report.unsupported.size, 5].min] += 1
  mechanics = report.unsupported.map { |l| [l, mechanic_for(l.text)] }
  mechanics.each { |l, m| rows << [card["name"], m, l.text, l.reason] }
  mechanics.map(&:last).uniq.each do |m|
    s = stats[m]
    s[:cards] += 1
    s[:sole] += 1 if mechanics.map(&:last).uniq.size == 1 && mechanics.size == 1
  end
  mechanics.each do |l, m|
    s = stats[m]
    s[:lines] += 1
    s[:reasons][l.reason] += 1
    s[:examples] << "#{card['name']}: #{l.text}" if s[:examples].size < 2 || only_mechanic
  end
end

if csv_path
  File.open(csv_path, "w") do |file|
    file.puts %w[card mechanic line reason].join("\t")
    rows.each { |row| file.puts row.map { _1.to_s.tr("\t\n", "  ") }.join("\t") }
  end
end

puts "scope: #{set_code || 'all Oracle cards'} (#{total} cards; tokens, basics excluded)"
puts format("fully parseable: %d / %d = %.1f%%", fully, total, 100.0 * fully / total)
if errored.positive?
  puts "checker crashed on #{errored} cards (counted as not parseable); top reasons:"
  crash_reasons.sort_by { -_2 }.first(8).each { |reason, n| puts "  #{n}\t#{reason}" }
end
puts
puts "cards by number of unsupported lines (5 = 5+)"
by_unsupported_count.sort.each { |n, c| puts "  #{n}\t#{c}" }
puts
puts "gaps by mechanic (cards counted per mechanic, so rows overlap)"
puts "lines\tcards\tsole\tmechanic"
shown = stats.sort_by { |_, v| -v[:cards] }
shown = shown.select { |m, _| m == only_mechanic } if only_mechanic
shown.first(only_mechanic ? 1 : top).each do |m, v|
  puts "#{v[:lines]}\t#{v[:cards]}\t#{v[:sole]}\t#{m}"
  next unless show_lines || only_mechanic

  puts "\t\t\ttop reasons: #{v[:reasons].sort_by { -_2 }.first(2).map { |r, n| "#{r[0, 60]} (#{n})" }.join('; ')}"
  v[:examples].each { puts "\t\t\t- #{_1[0, 160]}" }
end
