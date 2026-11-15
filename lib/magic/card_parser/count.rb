# frozen_string_literal: true

module Magic
  class CardParser
    # The "for each ..." in a variable amount -> a Ruby expression counting it, for
    # code with `controller` in scope. `this` is Ruby for the object itself ("other"
    # leaves it out): `source` in a static ability, Effect::THIS in an effect.
    #
    #   "Equipment you control"           -> controller.equipment.count
    #   "other Elf you control"           -> controller.permanents.by_type("Elf").except(source).count
    #   "card in your hand"               -> controller.hand.count
    #   "creature card in your graveyard" -> controller.graveyard.creatures.count
    #   "the number of colors among permanents you control" -> controller.colors_among_permanents
    module Count
      TYPE = /[A-Za-z][\w-]*/
      PERMANENTS = /\A(?<other>other )?(?<type>#{TYPE}) you control\z/
      # "instant and sorcery cards" / "instant and/or sorcery cards": either of the two types.
      INSTANT_OR_SORCERY = %r{instant (?:and/or|or|and) sorcery}
      GRAVEYARD = /\A(?:(?<type>#{INSTANT_OR_SORCERY}|#{TYPE}) )?cards? in your graveyard\z/

      # "colorless permanent you control" / "other colorless creature you control".
      COLORLESS = /\A(?<other>other )?colorless (?<kind>permanent|creature) you control\z/

      # "basic Island you control" (Tempest Djinn): basic lands of one land type.
      BASIC_LAND_TYPE = /\Abasic (?<type>Plains|Islands?|Swamps?|Mountains?|Forests?) you control\z/

      # "creature and/or enchantment you control": permanents of either type.
      EITHER_TYPE = %r{\A(?<a>#{TYPE}) (?:and/or|or|and) (?<b>#{TYPE}) you control\z}

      # "Elf on the battlefield": every permanent of the type, whoever controls it.
      ON_BATTLEFIELD = /\A(?<type>#{TYPE}) on the battlefield\z/

      # Card types with a named collection on Player (and so on its permanents).
      YOUR_PERMANENTS = { "creature" => "creatures", "land" => "lands", "artifact" => "artifacts", "enchantment" => "enchantments",
                          "planeswalker" => "planeswalkers", "equipment" => "equipment" }.freeze
      # ... and on a zone's cards.
      GRAVEYARD_CARDS = { "creature" => "creatures", "land" => "lands", "enchantment" => "enchantments" }.freeze

      # Vivid: "the number of colors among permanents you control".
      COLORS_AMONG = /\A(?:the number of colors|each color|color) among permanents you control\z/

      # "the greatest power among other creatures you control" (Prime Speaker Zegana), and "its power".
      # "the greatest power among Giants you control" (Pummeler for Hire) counts only that creature type.
      GREATEST_POWER = /\Athe greatest power among (?<other>other )?(?:creatures|(?<type>[A-Z][\w-]*)s) you control\z/
      ITS_POWER = /\A(?:its|~'s) power\z/
      # "the total power of creatures you control" (Ghalta, Primal Hunger).
      TOTAL_POWER = /\Athe total power of (?<other>other )?creatures you control\z/

      # "the sacrificed creature's toughness" (Ayli, Eternal Pilgrim): the permanent sacrificed to pay the cost, which
      # Costs::Sacrifice remembers as `state[:last_sacrificed]`.
      SACRIFICED_STAT = /\Athe sacrificed (?:creature|artifact|permanent)'s (?<stat>power|toughness|mana value)\z/

      # "the greatest mana value among cards in exile" (Ulamog, the Defiler): every card in exile, whoever owns it.
      GREATEST_MANA_VALUE_IN_EXILE = /\Athe greatest mana value among cards in exile\z/

      # "the greatest mana value among Elementals you control" (Sunderflock).
      GREATEST_MANA_VALUE_AMONG = /\Athe greatest mana value among (?<type>[A-Z][\w-]*?)s you control\z/

      # "the number of counters on ~" (Warden of the Grove).
      COUNTERS_ON_THIS = /\A(?:the number of )?counters on ~\z/

      # "the number of counters on permanents you control" (Hydra Trainer): every counter on your permanents.
      COUNTERS_ON_YOUR_PERMANENTS = /\A(?:the number of )?counters on permanents you control\z/

      # "+1/+1 counter on ~" / "oil counter on it": counters of one type on the object itself.
      TYPED_COUNTERS_ON_THIS = %r{\A(?<counter>[\w+/-]+) counters? on (?:~|it)\z}

      # "different mana value among nonland permanents you control" (Lunar Insight).
      DIFFERENT_MANA_VALUES = /\Adifferent mana values? among nonland permanents you control\z/
      # "attacking creature": the creatures declared as attackers (a trigger on `Events::FinalAttackersDeclared`).
      ATTACKING_CREATURES = /\Aattacking creatures?\z/
      # "the number of attacking creatures you control" (Kinscaer Sentry): read from the turn, not from an event.
      ATTACKING_CREATURES_YOU_CONTROL = /\A(?:the number of )?attacking creatures you control\z/
      # "attacking Elf you control" (Dwynen, Gilt-Leaf Daen): your attackers of one creature type.
      ATTACKING_TYPE_YOU_CONTROL = /\A(?:the number of )?attacking (?<type>[A-Z][\w-]*) you control\z/

      # "other creatures you control named ~" (Hare Apparent): creatures sharing the object's name.
      OTHER_NAMED_THIS = /\A(?:the number of )?other creatures you control named ~\z/

      # "the amount of life you gained this turn" (Midnight Snack), from the turn's event log.
      # "the amount of life you've gained this turn" (Voracious Wurm) too.
      LIFE_GAINED_THIS_TURN = /\A(?:the )?amount of life you(?:'ve)? gained this turn\z/

      # "card you've drawn this turn" (Deem Inferior) and "1 life your opponents have lost this turn" (Bloodsoaked Insight).
      CARDS_DRAWN_THIS_TURN = /\A(?:the number of )?cards? you've drawn this turn\z/
      OPPONENTS_LIFE_LOST_THIS_TURN = /\A(?:the amount of )?(?:1 )?life your opponents have lost this turn\z/

      # "the number of card types among cards in your graveyard" (Nethergoyf).
      CARD_TYPES_IN_GRAVEYARD = /\A(?:the number of )?card types among cards in your graveyard\z/

      # "the mana value of that spell" (a spell-cast trigger, where `event.spell` is the spell).
      MANA_VALUE_OF_SPELL = /\Athe mana value of that spell\z/
      # "for each of that spell's colors" (Ramos, Dragon Engine).
      COLORS_OF_SPELL = /\A(?:of )?that spell's colors\z/

      # "the number of creatures that died this turn" (Spymaster's Vault), from the turn's event log.
      # "for each creature that died this turn" (Bloodcrazed Paladin) is the singular form.
      CREATURES_DIED_THIS_TURN = /\A(?:the number of )?(?<nontoken>nontoken )?creatures? that died this turn\z/
      # "the total mana value of instant and sorcery cards in your graveyard" (Inferno Project).
      TOTAL_MANA_VALUE_IN_GRAVEYARD = /\Athe total mana value of (?<type>#{INSTANT_OR_SORCERY}|#{TYPE}) cards in your graveyard\z/
      # "the number of creatures that entered the battlefield under your control this turn" (Kinbinding).
      CREATURES_ENTERED_THIS_TURN = /\A(?:the number of )?creatures that entered the battlefield under your control this turn\z/

      # "your life total" (Ajani, Caller of the Pride's −8), never below zero.
      YOUR_LIFE_TOTAL = /\Ayour life total\z/

      # "the number of opponents you have" / "opponent you have" / "for each opponent": counted, not a literal 1, though
      # the engine plays two-player games.
      OPPONENTS = /\A(?:the number of )?opponents?(?: you have)?\z/
      # "your devotion to white" (Evangel of Heliod): mana symbols of the color among your permanents' mana costs.
      DEVOTION = /\Ayour devotion to (?<color>white|blue|black|red|green)\z/
      # "basic land type among lands you control" (domain: Spore Burst, Ordered Migration).
      BASIC_LAND_TYPES_AMONG = /\A(?:the number of )?basic land types? among lands you control\z/
      # "creature your opponents control" (Ezuri's Predation).
      OPPONENTS_CREATURES = /\A(?:the number of )?creatures? your opponents control\z/
      # "nontoken creature you control" / "legendary creature you control" / "tapped creature you control" / "basic land
      # you control" / "token you control" / "multicolored permanent you control": your permanents with one quality.
      QUALIFIED = /\A(?<other>other )?(?<quality>nontoken|legendary|tapped|untapped|basic|multicolored) (?<type>#{TYPE}) you control\z/
      QUALITIES = { "nontoken" => "!_1.token?", "legendary" => "_1.legendary?", "tapped" => "_1.tapped?", "untapped" => "_1.untapped?",
                    "basic" => "_1.basic_land?", "multicolored" => "_1.multi_colored?" }.freeze
      TOKENS = /\A(?:the number of )?tokens? you control\z/
      # "card named ~ in your graveyard" (Undead Servant).
      NAMED_THIS_IN_GRAVEYARD = /\A(?:the number of )?cards? named ~ in your graveyard\z/

      # "half the number of artifacts you control, rounded down" (or up).
      HALF = /\Ahalf (?<what>.+?), rounded (?<direction>down|up)\z/

      # "twice the number of creatures you control".
      TWICE = /\Atwice (?<what>.+)\z/

      # "creature you control and each creature card in your graveyard" / "the number of Elves you control plus
      # the number of Elf cards in your graveyard" (Gloom Ripper): two counts added together.
      SUM = /\A(?<first>.+?) (?:and each|plus) (?<second>.+)\z/

      def self.parse(text, this: "source")
        if (m = SUM.match(text))
          first = parse(m[:first], this:)
          second = parse(m[:second], this:)
          return "(#{first} + #{second})" if first && second
        end

        if (m = HALF.match(text))
          return unless (count = parse(m[:what], this:))

          return m[:direction] == "down" ? "(#{count} / 2)" : "((#{count} + 1) / 2)"
        end

        if (m = TWICE.match(text))
          return unless (count = parse(m[:what], this:))

          return "(#{count} * 2)"
        end

        return "Magic::CardTypes.among(controller.graveyard.cards).count" if CARD_TYPES_IN_GRAVEYARD.match?(text)
        return "[controller.life, 0].max" if YOUR_LIFE_TOTAL.match?(text)
        return "event.spell.mana_value" if MANA_VALUE_OF_SPELL.match?(text)
        return "event.spell.colors.size" if COLORS_OF_SPELL.match?(text)
        return "game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == controller }" if CARDS_DRAWN_THIS_TURN.match?(text)
        if (m = CREATURES_DIED_THIS_TURN.match(text))
          return "game.current_turn.events.count { _1.is_a?(Events::CreatureDied)#{' && !_1.permanent.token?' if m[:nontoken]} }"
        end
        return "game.opponents(controller).count" if OPPONENTS.match?(text)
        return "controller.devotion(:#{$~[:color]})" if DEVOTION.match(text)
        return "%w[Plains Island Swamp Mountain Forest].count { |type| controller.lands.any? { _1.type?(type) } }" if BASIC_LAND_TYPES_AMONG.match?(text)
        return "game.opponents(controller).sum { _1.creatures.count }" if OPPONENTS_CREATURES.match?(text)
        return "controller.permanents.count(&:token?)" if TOKENS.match?(text)
        return "controller.graveyard.cards.count { _1.name == #{this}.name }" if NAMED_THIS_IN_GRAVEYARD.match?(text)
        if (m = QUALIFIED.match(text.delete_prefix("the number of "))) && (m[:quality] != "basic" || m[:type] == "land")
          permanents = collection("controller", YOUR_PERMANENTS, Condition.singular(m[:type]), all: "controller.permanents")
          return "#{permanents}#{".except(#{this})" if m[:other]}.count { #{QUALITIES.fetch(m[:quality])} }"
        end
        return "game.current_turn.events.count { |e| e.is_a?(Events::EnteredTheBattlefield) && e.permanent.creature? && e.permanent.controller == controller }" if CREATURES_ENTERED_THIS_TURN.match?(text)
        return "#{graveyard_cards($~[:type])}.sum(&:mana_value)" if TOTAL_MANA_VALUE_IN_GRAVEYARD.match(text)
        return "controller.opponents_life_lost_this_turn" if OPPONENTS_LIFE_LOST_THIS_TURN.match?(text)
        return "game.current_turn.events.select { |e| e.is_a?(Events::LifeGain) && e.player == controller }.sum(&:life)" if LIFE_GAINED_THIS_TURN.match?(text)
        return "controller.creatures.count { _1 != #{this} && _1.name == #{this}.name }" if OTHER_NAMED_THIS.match?(text)
        return "controller.colors_among_permanents" if COLORS_AMONG.match?(text)
        return "controller.permanents.reject(&:land?).map(&:mana_value).uniq.count" if DIFFERENT_MANA_VALUES.match?(text)
        return "event.attacks.count { _1.attacker.controller == controller }" if ATTACKING_CREATURES.match?(text)
        return "game.current_turn.attacks.count { _1.attacker.controller == controller }" if ATTACKING_CREATURES_YOU_CONTROL.match?(text)
        if (m = ATTACKING_TYPE_YOU_CONTROL.match(text)) && Magic::Types::Creatures.values.include?(m[:type])
          type = m[:type]
          return "game.current_turn.attacks.count { _1.attacker.controller == controller && _1.attacker.type?(#{type.inspect}) }"
        end

        if GREATEST_POWER.match(text)
          by_type = ".by_type(#{CreatureType.singular($~[:type]).inspect})" if $~[:type]
          return "(controller.creatures#{by_type}#{".except(#{this})" if $~[:other]}.map(&:power).max || 0)"
        end
        return "controller.creatures#{".except(#{this})" if $~[:other]}.sum(&:power)" if TOTAL_POWER.match(text)
        return "controller.permanents.sum { _1.counters.count }" if COUNTERS_ON_YOUR_PERMANENTS.match?(text)
        return "#{this}.power" if ITS_POWER.match?(text)
        return "#{this}.state[:last_sacrificed].#{$~[:stat].tr(' ', '_')}" if SACRIFICED_STAT.match(text)
        return "(game.exile.cards.map(&:mana_value).max || 0)" if GREATEST_MANA_VALUE_IN_EXILE.match?(text)
        if (m = GREATEST_MANA_VALUE_AMONG.match(text))
          return "(controller.creatures.by_type(#{CreatureType.singular(m[:type] + 's').inspect}).map(&:mana_value).max || 0)"
        end

        text = text.delete_prefix("the number of ")
        if (m = BASIC_LAND_TYPE.match(text))
          "controller.lands.basic_lands.by_type(#{m[:type].delete_suffix('s').sub('Plain', 'Plains').inspect}).count"
        elsif (m = COLORLESS.match(text))
          kind = m[:kind] == "creature" ? "creatures" : "permanents"
          "controller.#{kind}#{".except(#{this})" if m[:other]}.count(&:colorless?)"
        elsif (m = EITHER_TYPE.match(text))
          types = [m[:a], m[:b]].map { Condition.singular(_1).then { |t| t[0].upcase + t[1..] }.inspect }.join(", ")
          "controller.permanents.count { _1.any_type?(#{types}) }"
        elsif (m = PERMANENTS.match(text))
          permanents = collection("controller", YOUR_PERMANENTS, Condition.singular(m[:type]), all: "controller.permanents")
          "#{permanents}#{".except(#{this})" if m[:other]}.count"
        elsif (m = ON_BATTLEFIELD.match(text))
          "game.battlefield.permanents.by_type(#{Condition.singular(m[:type]).then { _1[0].upcase + _1[1..] }.inspect}).count"
        elsif text.match?(COUNTERS_ON_THIS)
          "#{this}.counters.count"
        elsif (m = TYPED_COUNTERS_ON_THIS.match(text))
          begin
            counter = Magic::Counters[m[:counter].downcase].name.split("::").last
            "#{this}.counters.of_type(Counters::#{counter}).count"
          rescue RuntimeError => e
            raise unless e.message.start_with?("Unknown counter type")
          end
        elsif text == "card in your hand"
          "controller.hand.count"
        elsif (m = GRAVEYARD.match(text))
          "#{graveyard_cards(m[:type])}.count"
        end
      end

      # The Ruby for the cards of `type` (nil: any) in your graveyard.
      def self.graveyard_cards(type)
        return "controller.graveyard.cards" unless type
        return 'controller.graveyard.cards.by_any_type("Instant", "Sorcery")' if INSTANT_OR_SORCERY.match?(type)

        collection("controller.graveyard", GRAVEYARD_CARDS, type)
      end

      # controller.creatures, or controller.permanents.by_type("Elf") for other types.
      def self.collection(owner, named, type, all: owner)
        method = named[type.downcase] and return "#{owner}.#{method}"

        "#{all}.by_type(#{(type[0].upcase + type[1..]).inspect})"
      end
    end
  end
end
