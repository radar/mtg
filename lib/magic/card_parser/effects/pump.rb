# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # Until end of turn: "~ gets +1/+0", "Target creature gets +2/+2 and gains
      # trample", "[Other] creatures you control gain flying and haste", "It gains
      # haste" (an earlier target), "Target creature gets +1/+1 for each Elf you
      # control" (the count, `per`, may also follow "until end of turn"; it's
      # taken once, as the effect resolves), "Creatures target player controls get +1/+1". "The attacking creature"
      # is what Rules::Trigger rewrites "it" to for "Whenever a creature you control attacks alone" (the lone attacker).
      #
      # "Each creature you control gets +3/+3 until end of turn and must be blocked this turn if able." (Joraga
      # Invocation) reads as "Creatures you control get ..."; the trailing clause is `must_be_blocked`
      # (`Permanent#must_be_blocked_this_turn!`), for the creatures pumped.
      class Pump < Data.define(:who, :reference, :power, :toughness, :per, :keywords, :until_next_turn, :must_be_blocked)
        include Effect

        WHO = /(?:(?<self>~)|(?<lone_attacker>the attacking creature)|(?:all )?(?<each>(?:other )?(?:modified )?creatures you control)|(?<typed>(?!All\b)(?-i:[A-Z][a-z]+)) creatures you control|(?<player_creatures>creatures target player controls)|(?<opponent_creatures>creatures your opponents control)|#{PermanentTarget::REFERENCE})/i
        KEYWORDS = /[\w ,]+?/
        PER = /[^.]+?/
        LINE = %r{\A#{WHO} (?:gets? (?<power>[+-](?:\d+|X))/(?<toughness>[+-](?:\d+|X))(?: for each (?<per>#{PER}))?(?: and gains? (?<with>#{KEYWORDS}))?|(?:also )?gains? (?<only>#{KEYWORDS})) (?<duration>until end of turn|until your next turn)(?: for each (?<per_after>#{PER}))?(?<must_be_blocked> and must be blocked this turn if able)?\.?\z}i

        def initialize(who:, reference:, power:, toughness:, per:, keywords:, until_next_turn: false, must_be_blocked: false) = super

        def self.parse(text)
          # "Until end of turn, creatures you control get +1/+1 and gain haste." (duration first)
          text = "#{$~[:rest]} until end of turn" if /\AUntil end of turn, (?<rest>.+?)\.?\z/i.match(text)
          # "Each creature you control gets" is "Creatures you control get".
          text = text.sub(/\AEach (other )?creature you control gets /i) { "#{$1 ? 'Other c' : 'C'}reatures you control get " }
          # "gains haste and gets +X/+0 until end of turn" is "gets +X/+0 and gains haste ...".
          text = text.sub(%r{ gains? (#{KEYWORDS}) and gets? ([+-](?:\d+|X)/[+-](?:\d+|X))}, ' gets \2 and gains \1')
          return unless (m = LINE.match(text))

          until_next_turn = m[:duration].downcase == "until your next turn"
          # "Until your next turn" is only supported for a plain power/toughness change.
          return if until_next_turn && (m[:with] || m[:only] || m[:per] || m[:per_after] || !m[:power] || m[:must_be_blocked])
          return if m[:kind] && !PermanentTarget.creature?(m)
          return if [m[:power], m[:toughness]].any? { _1&.end_with?("X") } && !Number.x_bound?

          keywords = []
          if (phrase = m[:with] || m[:only])
            keywords = Rules::Keywords.phrase(phrase) or return
          end
          if (phrase = m[:per] || m[:per_after])
            return unless m[:power] && (per = Count.parse(phrase, this: THIS))
          end
          who = m[:self] ? :self : m[:lone_attacker] ? :lone_attacker : m[:each]&.downcase || (m[:typed] && "typed:#{m[:typed]}") || (:player_creatures if m[:player_creatures]) || (:opponent_creatures if m[:opponent_creatures]) || :target
          reference = PermanentTarget.reference(m) if who == :target
          new(who:, reference:, power: stat(m[:power]), toughness: stat(m[:toughness]), per:,
              keywords:, until_next_turn:, must_be_blocked: !!m[:must_be_blocked])
        end

        # "+2" -> 2, "+X" -> the Ruby for X, "-X" -> its negation.
        def self.stat(text)
          return text&.to_i unless text&.end_with?("X")

          text.start_with?("-") ? "-(#{Number.parse('X')})" : Number.parse("X")
        end

        def target_choices = who == :player_creatures ? "game.players" : reference&.choices
        def optional_target? = !!reference&.optional
        def earlier_target? = !!reference&.earlier_target?

        def resolve_call
          case who
          when :self then calls(THIS)
          when :lone_attacker then calls("event.attacks.first.attacker")
          when :target then calls(reference.object)
          when :player_creatures then each("target.creatures")
          when :opponent_creatures then each("battlefield.not_controlled_by(controller).creatures")
          when "creatures you control" then each("battlefield.controlled_by(controller).creatures")
          when "modified creatures you control" then each("battlefield.controlled_by(controller).creatures.select(&:modified?)")
          when "other modified creatures you control"
            each("(battlefield.controlled_by(controller).creatures - [#{THIS}]).select(&:modified?)")
          when /\Atyped:(?<type>.+)\z/ then each("controller.creatures.by_type(#{$~[:type].inspect})")
          else each("(battlefield.controlled_by(controller).creatures - [#{THIS}])")
          end
        end

        private

        def each(collection)
          lines = calls("creature").lines
          return "#{collection}.each { |creature| #{lines.first.chomp} }" if lines.one?

          "#{collection}.each do |creature|\n#{lines.map { "  #{_1}" }.join.chomp}\nend"
        end

        # A fixed amount, or so many for each of `per`.
        def amount(value)
          return value unless per
          return 0 if value.respond_to?(:zero?) && value.zero?

          value == 1 ? per : "#{value} * #{per}"
        end

        def calls(target)
          lines = []
          if power && until_next_turn
            lines << "#{target}.modify_power_toughness_until_turn_of!(controller, #{power}, #{toughness})"
          elsif power
            lines << "pump #{target}, #{amount(power)}, #{amount(toughness)}"
          end
          keywords.each { lines << "give_keyword #{target}, #{_1.inspect}" }
          lines << "#{target}.must_be_blocked_this_turn!" if must_be_blocked
          lines.join("\n")
        end
      end
    end
  end
end
