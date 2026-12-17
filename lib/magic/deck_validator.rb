# frozen_string_literal: true

require "json"

module Magic
  # Preflight against a specific Oracle export. Keep the index outside the
  # game so that saving a game never serializes the entire card database.
  class DeckValidator
    COLORS = { "W" => :white, "U" => :blue, "B" => :black, "R" => :red, "G" => :green }.freeze
    BASIC_TYPES = %w[Plains Island Swamp Mountain Forest].zip(COLORS.keys).to_h.freeze
    NUMBERS = %w[zero one two three four five six seven eight nine ten eleven twelve].freeze

    def self.load(path = Dir[File.expand_path("../../data/oracle-cards-*.jsonl", __dir__)].max, **options)
      raise ArgumentError, "Supply an Oracle JSONL file" unless path

      new(File.foreach(path).lazy.map { JSON.parse(_1) }, **options)
    end

    def initialize(records, interchangeable_names: {})
      @cards = {}
      identities = {}
      records.each do |record|
        next unless record["legalities"]
        next if %w[token double_faced_token emblem art_series].include?(record["layout"])

        face = record.dig("card_faces", 0) || record
        info = record.slice("name", "legalities", "color_identity", "produced_mana")
          .merge(face.slice("type_line", "oracle_text", "power", "toughness"))
        info = identities[record["oracle_id"]] ||= info if record["oracle_id"]
        @cards[record.fetch("name").downcase] = info
        @cards[face.fetch("name").downcase] ||= info
      end
      interchangeable_names.each { |name, original| @cards[name.downcase] = @cards.fetch(original.downcase) }
    end

    # The main deck includes commanders. A separately registered commander
    # is counted once by physical identity when validating a Player.
    def validate_player!(player, format:)
      deck = player.library.to_a
      leaders = player.commanders
      deck = deck + leaders.reject { |leader| deck.any? { _1.equal?(leader) } }
      problems = errors(format:, deck: deck.map(&:name), commanders: leaders.map(&:name),
        chosen_colors: leaders.to_h { [_1.name, _1.commander_color] }.compact)
      raise ArgumentError, problems.join(", ") if problems.any?

      leaders.flat_map { @cards.fetch(_1.name.downcase).fetch("color_identity") }.uniq.map { COLORS.fetch(_1) } | leaders.filter_map(&:commander_color)
    end

    def errors(format:, deck:, commanders: [], sideboard: [], chosen_colors: {})
      raise ArgumentError, "Unsupported format" unless %i[standard commander].include?(format)

      issues = []
      commander = format == :commander
      if commander
        issues << "Expected 100 cards including commanders" unless deck.size == 100
        issues << "Commander has no sideboard" unless sideboard.empty?
      else
        issues << "Expected at least 60 cards" if deck.size < 60
        issues << "Expected at most 15 sideboard cards" if sideboard.size > 15
        issues << "Standard has no commanders" if commanders.any?
      end
      lookup = lambda do |name|
        card = @cards[name.downcase]
        issues << "Unknown card #{name}" unless card
        card
      end
      main = deck.filter_map(&lookup)
      leaders = commanders.filter_map(&lookup)
      if commander
        issues << "Invalid commander designation" unless valid_leaders?(leaders) && leaders.size == commanders.size
        issues << "Commander missing from deck" unless (leaders - main).empty?
      end
      identity = leaders.flat_map { _1.fetch("color_identity") }.uniq
      commanders.each do |name|
        record = @cards[name.downcase]
        next unless record

        if record["oracle_text"].to_s.include?("choose a color before the game begins")
          color = COLORS.key(chosen_colors[name])
          color ? identity.push(color) : issues.push("Choose a color for #{name}")
        elsif chosen_colors.key?(name)
          issues << "#{name} cannot choose a color"
        end
      end
      (main + sideboard.filter_map(&lookup)).tally.each do |card, count|
        name = card.fetch("name")
        issues << "#{name} is not legal in #{format}" unless card.dig("legalities", format.to_s) == "legal"
        issues << "Too many copies of #{name}" if count > copy_limit(card, commander ? 1 : 4)
        next unless commander

        colors = card.fetch("color_identity")
        basics = card.fetch("type_line").split & BASIC_TYPES.keys
        colors |= (card["produced_mana"] || basics.map { BASIC_TYPES.fetch(_1) }) & COLORS.keys if basics.any?
        issues << "#{name} is outside commander color identity" unless (colors - identity).empty?
      end
      issues.uniq
    end

    private

    def copy_limit(card, default)
      return Float::INFINITY if card["type_line"].match?(/\bBasic\b.*\bLand\b/)
      text = card["oracle_text"].to_s
      return Float::INFINITY if text.include?("A deck can have any number of cards named")
      limit = text[/A deck can have up to (\w+) cards named/, 1]
      NUMBERS.index(limit) || default
    end

    def eligible?(card)
      type = card["type_line"]
      card["oracle_text"].to_s.include?("can be your commander") ||
        (type.include?("Legendary") && (type.match?(/\b(Creature|Vehicle)\b/) ||
          (type.include?("Spacecraft") && card["power"] && card["toughness"])))
    end

    def valid_leaders?(leaders)
      return eligible?(leaders.first) if leaders.one?
      return false unless leaders.size == 2 && leaders.uniq.size == 2

      leaders.permutation.any? do |a, b|
        first, second = [a, b].map { _1["oracle_text"].to_s }
        next false unless eligible?(a)
        next true if first.include?("Choose a Background") && b["type_line"].match?(/Legendary Enchantment .*Background/)
        next false unless eligible?(b)
        next true if first.match?(/Doctor['’]s companion/) && b["type_line"].end_with?("— Time Lord Doctor")
        next true if first.lines.any? { _1.split(" (").first.strip == "Partner with #{b['name']}" } &&
          second.lines.any? { _1.split(" (").first.strip == "Partner with #{a['name']}" }

        keywords = [first, second].map do |text|
          text.lines.map { _1.split(" (").first.strip }.grep(/\A(?:Partner(?:\s*—.*)?|Friends forever)\z/)
        end
        (keywords.first & keywords.last).any?
      end
    end
  end
end
