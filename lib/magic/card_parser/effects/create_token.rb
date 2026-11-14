# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 1/1 white Human Warrior creature token."
      # "Create two 1/1 colorless Thopter artifact creature tokens with flying."
      # "Target player creates a 1/1 green and white Kithkin creature token."
      # "Create a tapped 1/1 black Rat creature token for each creature card in your graveyard."
      # "Create a number of 1/1 white Rabbit creature tokens equal to the number of other creatures you control named ~."
      # "Create four 3/3 blue Serpent creature tokens named Koma's Coil."
      # "Create Scion of the Deep, a legendary 8/8 blue Octopus creature token."
      # "Create X 1/1 red Goblin creature tokens. They gain haste until end of turn."
      # "Create two 1/1 black Rat creature tokens with "This token can't block.""
      # "Create two 1/1 white Soldier creature tokens that are tapped and attacking." / "... token that's tapped and
      # attacking." / "Create a tapped and attacking ...": `attacking: true` with the opponent as the attack target (two
      # players). The token was never declared as an attacker, so "whenever a creature attacks" doesn't trigger for it.
      # "Create X X/X green Ooze creature tokens." (X/X: `base_power:`/`base_toughness:`) and "Create X 1/1 green
      # Forest Dryad land creature tokens." (basic land types among the subtypes) take X like the amount does.
      class CreateToken < Data.define(:amount, :power, :toughness, :colors, :subtypes, :artifact, :keywords, :changeling, :who, :tapped, :legendary, :token_name, :haste_until_eot, :cant_block, :attacking, :land)
        include Effect

        def initialize(changeling: false, who: nil, tapped: false, legendary: false, token_name: nil, haste_until_eot: false, cant_block: false, attacking: false, land: false, **fields) = super

        COLORS = %w[white blue black red green].freeze
        BASIC_LAND_TYPES = %w[Plains Island Swamp Mountain Forest].freeze
        LINE = %r{\A(?:(?<who>Target player|Target opponent|Its controller) creates|[Cc]reate) (?:(?<given_name>[A-Z][\w' ]*?), an?|(?<amount>a number of|\w+)) (?:(?<tapped>tapped )(?<attacking>and attacking )?)?(?<legendary>legendary )?(?<power>\d+|X)/(?<toughness>\d+|X) (?<colors>colorless|[a-z]+(?: and [a-z]+)?) (?<subtypes>(?:[A-Z][\w-]* )+)(?<land>land )?(?<artifact>artifact )?creature tokens?(?: named (?<name>[^.]+?))?(?: with (?<keywords>[\w ,]+?))?(?: with "(?<ability>This token can't block\.)")?(?<attacking_after> that(?:'s| are) tapped and attacking)?(?<tail> for each [^.]+| equal to [^.]+)?(?<haste>\. They gain haste until end of turn)?\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          colors = m[:colors] == "colorless" ? [] : m[:colors].split(" and ")
          return unless (colors - COLORS).empty?
          # A land creature token's land subtypes: only the basic land types.
          return if m[:land] && (m[:artifact] || (m[:subtypes].split & BASIC_LAND_TYPES).empty?)

          words = m[:keywords].to_s.split(/,? and |, /)
          changeling = !words.delete("changeling").nil?
          keywords = words.any? ? Rules::Keywords.parse(words.join(", ")) : Rules::Keywords.new(keywords: [])
          return unless keywords

          amount = amount_of(m) or return
          attacking = !(m[:attacking] || m[:attacking_after]).nil?
          new(amount:, power: stat(m[:power]), toughness: stat(m[:toughness]),
              colors: colors.map(&:to_sym), subtypes: m[:subtypes].strip, artifact: !m[:artifact].nil?,
              keywords: keywords.keywords, changeling: changeling, who: m[:who]&.downcase,
              tapped: !m[:tapped].nil? || attacking, legendary: !m[:legendary].nil?, token_name: m[:given_name] || m[:name],
              haste_until_eot: !m[:haste].nil?, cant_block: !m[:ability].nil?, attacking:, land: !m[:land].nil?)
        end

        # "3" -> 3; "X" -> Ruby for X (the `where X is` count, else the spell's or ability's X).
        def self.stat(text) = text == "X" ? x : text.to_i

        def self.x = Number.x_bound? ? Number.parse("X") : "value_for_x"

        # "two" / "X" / "a number of ... equal to <count>" / "a ... for each <count>" -> an Integer or Ruby.
        def self.amount_of(m)
          tail = m[:tail].to_s.strip
          # A spell's own X (Decree of Justice): see EffectList#spell_source.
          return "value_for_x" if tail.empty? && m[:amount] == "X" && !Number.x_bound?
          return Number.parse(m[:amount] || "a") if tail.empty?

          count = Count.parse(tail.sub(/\A(?:for each|equal to) /, ""), this: Effect::THIS) or return
          if tail.start_with?("for each")
            n = Number.parse(m[:amount] || "a")
            n == 1 ? count : "#{n} * #{count}"
          elsif m[:amount] == "a number of"
            count
          end
        end

        def uses_x? = [amount, power, toughness].include?("value_for_x")

        def x_stats? = power.is_a?(String) || toughness.is_a?(String)

        def target_choices = { "target player" => "game.players", "target opponent" => "game.opponents(controller)" }[who]

        # "Its controller creates ..." after "Counter target spell.": the spell's controller, from the earlier target.
        def earlier_target? = who == "its controller"

        def token_const = "#{CardGenerator.const_name(token_name || subtypes)}Token"

        def resolve_call
          args = ["token: #{token_const}"]
          args << "amount: #{amount}" unless amount == 1
          args << (who == "its controller" ? "controller: target.player" : "controller: target") if who
          args << "enters_tapped: true" if tapped
          args.push("base_power: #{power}", "base_toughness: #{toughness}") if x_stats?
          args.push("attacking: true", "attack_target: game.opponents(controller).first") if attacking
          call = "create_token(#{args.join(', ')})"
          return call unless haste_until_eot

          "Array(#{call}).each { |token| give_keyword(token, :haste) }"
        end

        def definitions
          type_macro = if artifact then "artifact_creature_type"
                       elsif legendary then "legendary_creature_type"
                       else "creature_type"
                       end
          type_line = if land
                        words = subtypes.split
                        lands = (words & BASIC_LAND_TYPES).map { "T::Lands::#{_1}" }
                        creatures = (words - BASIC_LAND_TYPES).map { "*creature_types(#{_1.inspect})" }
                        "type #{['T::Land', 'T::Creature', *lands, *creatures].join(', ')}"
                      else
                        "#{type_macro} #{subtypes.inspect}"
                      end
          # X/X: 0/0 here; `create_token` gets `base_power:`/`base_toughness:` (see resolve_call).
          lines = [type_line, "power #{x_stats? ? 0 : power}", "toughness #{x_stats? ? 0 : toughness}"]
          lines << "colors #{colors.map(&:inspect).join(', ')}" if colors.any?
          all_keywords = changeling ? [*keywords, :changeling] : keywords
          lines << "keywords #{all_keywords.map(&:inspect).join(', ')}" if all_keywords.any?
          lines << "def can_block?(_) = false" if cant_block
          "#{token_const} = Token.create #{(token_name || subtypes).inspect} do\n#{lines.map { "  #{_1}\n" }.join}end\n"
        end
      end
    end
  end
end
