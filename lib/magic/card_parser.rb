# frozen_string_literal: true

module Magic
  # Parses the plain-text card format (name + mana cost, type line, rules lines,
  # P/T) into a Result. Header, type line and P/T are handled here; each rules
  # line is handed to the first class in CardParser::Rule.all that recognises it
  # (see lib/magic/card_parser/rules/). A line no rule recognises raises
  # UnsupportedCard.
  #
  #   Aegis Turtle {U}
  #   Creature — Turtle
  #
  #   0/5
  class CardParser
    class ParseError < StandardError; end
    class UnsupportedCard < ParseError; end

    Result = Struct.new(:name, :mana_cost, :supertypes, :types, :subtypes, :rules, :power, :toughness, :loyalty, :color_indicator, :back_face, :levels, keyword_init: true) do
      # The Class level (2, 3, ...) a rule was printed under (Rules::ClassLevel); 1 for every other rule.
      def level_of(rule) = levels&.fetch(rule, nil) || 1

      def creature?
        types.include?("Creature")
      end

      def legendary?
        supertypes.include?("Legendary")
      end

      def keywords
        rules.grep(Rules::Keywords).flat_map(&:keywords)
      end

      # Every rule that isn't a keyword line.
      def abilities
        rules.reject { |rule| rule.is_a?(Rules::Keywords) }
      end
    end

    SUPERTYPES = %w[Legendary Basic Snow World].freeze
    NAME_AND_COST = /\A(?<name>.+?)(?:\s+(?<cost>(?:\{[^}]+\})+))?\z/
    # Current card text says "this creature" where older text used the card's name.
    THIS_OBJECT = /\b[Tt]his (?:creature|artifact|enchantment|land|permanent|Equipment|Aura|Saga|spell|card|Vehicle)\b/
    # A card may also call itself by one of its own subtypes or card types ("When this Class enters",
    # "this Siege", "This Spacecraft gets +2/+0", "this battle"): only the card's own, so "this Siege" on a
    # non-Siege stays as written.
    def self.self_reference(types, subtypes)
      words = subtypes + types.map(&:downcase)
      return THIS_OBJECT if words.empty?

      /#{THIS_OBJECT}|\b[Tt]his (?:#{words.map { Regexp.escape(_1) }.join('|')})\b/
    end

    # "*/1+*": the toughness is the number plus a characteristic-defining amount, so its base is the number.
    PT = %r{\A(?<power>-?\d+|\*)/(?<toughness>-?\d+(?:\+\*)?|\*)\z}
    LOYALTY = /\ALoyalty: (?<loyalty>\d+)\z/i

    # Every class in lib/magic/card_parser/<dir>/, so a new file needs no registration.
    def self.load_all(dir, namespace)
      Dir[File.join(__dir__, "card_parser", dir, "*.rb")].sort.map do |path|
        namespace.const_get(File.basename(path, ".rb").split("_").map(&:capitalize).join)
      end
    end

    FACE_SEPARATOR = /^----\s*$/
    COLOR_INDICATOR = /\AColor Indicator: (?<colors>.+)\z/i

    # A double-faced card is its two faces' texts joined by a "----" line: the front face, then the
    # back (whose header has no mana cost and may be followed by a "Color Indicator: Black" line).
    def self.parse(text)
      front, back = text.split(FACE_SEPARATOR, 2)
      return new(text).parse unless back

      short_names = [front, back].filter_map { |face| first_name_of(face) }
      new(front, short_names:).parse.tap { |result| result.back_face = new(back, short_names:).parse }
    end

    # "Trystan" from "Trystan, Callous Cultivator".
    def self.first_name_of(face_text)
      name = face_text.strip.lines.first.to_s[/\A[^{\n]+/].to_s.strip
      name.split(",").first if name.include?(",")
    end

    def initialize(text, short_names: [])
      @name = text.strip.lines.first.to_s[/\A[^{\n]+/].to_s.strip
      # A double-faced card's rules text may call either face by its first name ("transform Eirdu").
      @short_names = short_names
      # A legendary "Name, Title" card calls itself by its first name ("Anafenza endures 2").
      @short_names += [@name.split(",").first] if @name.include?(",") && !@short_names.include?(@name.split(",").first)
      @lines = text.strip.lines.map { |line| line.gsub(/\s*\([^)]*\)/, "").strip }.reject(&:empty?)
      # A legendary card with a title and no comma ("Imskir Iron-Eater") may still call itself "Imskir".
      first_word = @name.split.first
      @short_names += [first_word] if @name.include?(" ") && !@name.include?(",") && @lines[1].to_s.start_with?("Legendary") && !@short_names.include?(first_word)
    end

    def parse
      raise ParseError, "expected name, type line and power/toughness" if @lines.size < 2

      header, *rest = @lines
      color_indicator = parse_color_indicator(rest.shift) if rest.first&.match?(COLOR_INDICATOR)
      type_line, *rest = rest
      pt_line = rest.pop if rest.last&.match?(PT)
      loyalty = LOYALTY.match(rest.pop)[:loyalty].to_i if rest.last&.match?(LOYALTY)
      supertypes, types, subtypes = parse_type_line(type_line)
      rules = parse_rules(rest.map { |line| own_name_to_tilde(line) })

      header_match = NAME_AND_COST.match(header) or raise ParseError, "bad name line: #{header}"
      pt = PT.match(pt_line) if pt_line
      raise ParseError, "creature needs power/toughness" if types.include?("Creature") && pt.nil?
      raise UnsupportedCard, "a * power needs a rule defining it" if pt && pt[:power] == "*" && rules.none? { _1.is_a?(Rules::CharacteristicPower) || _1.defines_star_stats? }
      raise ParseError, "planeswalker needs a \"Loyalty: N\" line" if types.include?("Planeswalker") && loyalty.nil?

      Result.new(
        name: header_match[:name],
        mana_cost: ManaCost.parse(header_match[:cost]),
        supertypes:, types:, subtypes:, rules:,
        power: pt && pt[:power].to_i, # "*" is 0 here; Rules::CharacteristicPower supplies the value
        toughness: pt && pt[:toughness].to_i,
        loyalty:,
        color_indicator:,
        levels: @levels
      )
    end

    # The rules lines as the rules see them (ability words stripped, own name as "~"), without header,
    # type line, P/T or loyalty.
    def rules_lines
      _header, *rest = @lines
      rest.shift if rest.first&.match?(COLOR_INDICATOR)
      rest.shift
      rest.pop if rest.last&.match?(PT)
      rest.pop if rest.last&.match?(LOYALTY)
      rest.map { own_name_to_tilde(_1).sub(ABILITY_WORD, "") }
    end

    # The first rule that recognises the line, or nil. A rule may raise UnsupportedCard instead.
    def rule_for(line)
      Rule.all.lazy.filter_map { |rule| rule.parse(line) }.first
    end

    private

    def own_name_to_tilde(line)
      # A token's own name ("tokens named Koma's Coil") stays as written.
      token_names = []
      line = line.gsub(/(?<=tokens named |token named )[^.]+/) { token_names << $&; "\u0000" }
      line = line.gsub(@name, "~")
      @short_names.each { |short| line = line.gsub(/\b#{Regexp.escape(short)}\b/, "~") }
      line.gsub(this_object, "~").gsub("\u0000") { token_names.shift }
    end

    # THIS_OBJECT plus the card's own types and subtypes (from the type line, after any colour indicator).
    def this_object
      @this_object ||= begin
        type_line = @lines[1].to_s.match?(COLOR_INDICATOR) ? @lines[2] : @lines[1]
        _supertypes, types, subtypes = type_line ? parse_type_line(type_line) : [[], [], []]
        self.class.self_reference(types, subtypes)
      end
    end

    # "Color Indicator: Black" / "Blue and Red" -> [:black] / [:blue, :red]
    def parse_color_indicator(line)
      names = COLOR_INDICATOR.match(line)[:colors].downcase.split(/,\s*|\s+and\s+/)
      names.map do |name|
        color = %w[white blue black red green].find { _1 == name } or raise UnsupportedCard, "unknown colour: #{name}"
        color.to_sym
      end
    end

    def parse_type_line(line)
      left, right = line.split(/\s+[—-]\s+/, 2)
      words = left.split
      supertypes = words & SUPERTYPES
      [supertypes, words - supertypes, right.to_s.split]
    end

    # An italic ability word ("Vivid — ", "Landfall — ") is flavour.
    ABILITY_WORD = /\A[A-Z][a-z]+(?: [a-z]+)* — /

    # A Class's "{cost}: Level N" line starts level N's section (Rules::ClassLevel): each section merges on its own
    # and its rules are recorded in @levels, so the generator can gate them. Other cards have one section, level 1.
    def parse_rules(lines)
      level = 1
      sections = Hash.new { |hash, key| hash[key] = [] }
      lines.map { _1.sub(ABILITY_WORD, "") }.each do |line|
        rule = rule_for(line) or
          raise UnsupportedCard, "rules text not supported: #{line}"
        level = rule.level if rule.is_a?(Rules::ClassLevel)
        sections[rule.is_a?(Rules::ClassLevel) ? 1 : level] << rule
      end
      @levels = {}.compare_by_identity
      sections.flat_map do |section_level, parsed|
        merged = parsed.group_by(&:class).flat_map { |klass, rules| klass.merge(rules) }
        merged.each { @levels[_1] = section_level } if section_level > 1
        merged
      end
    end
  end
end
