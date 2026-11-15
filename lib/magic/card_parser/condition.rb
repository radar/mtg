# frozen_string_literal: true

module Magic
  class CardParser
    # The "as long as ..." of a static ability -> a Ruby expression for its
    # `conditions` block (controller, source and game are in scope there).
    #
    #   "you control an artifact"            -> controller.artifacts.any?
    #   "you control another Elf"            -> controller.permanents.by_type("Elf").except(source).any?
    #   "you control three or more creatures" -> controller.creatures.count >= 3
    #   "it's your turn"                     -> game.current_turn.active_player == controller
    #   "you have no cards in hand"          -> controller.hand.empty?
    #   "you have 30 or more life"           -> controller.life >= 30
    #   "~ is tapped"                        -> source.tapped?
    module Condition
      ONE = /\Ayou control (?:an?|(?<another>another)) (?<type>#{Count::TYPE})\z/
      MANY = /\Ayou control (?<amount>\d+|\w+) or more (?<types>#{Count::TYPE})\z/
      NONE = /\Ayou control no (?<other>other )?(?<types>#{Count::TYPE})\z/
      LIFE = /\A(?<who>you have|an opponent has) (?<amount>\d+|\w+) or (?<cmp>more|less) life\z/
      # "you control seven or more lands and/or Treefolk" (Tend the Sprigs): permanents that are either, counted once.
      MANY_EITHER = %r{\Ayou control (?<amount>\d+|\w+) or more (?<a>#{Count::TYPE}) and/or (?<b>#{Count::TYPE})\z}
      GRAVEYARD =/\Athere are (?<amount>\d+|\w+) or more (?:(?<type>creature|land|enchantment|#{Count::INSTANT_OR_SORCERY}) )?cards in your graveyard\z/
      # "you have at least 10 life more than your starting life total" (Ayli, Eternal Pilgrim).
      LIFE_MORE_THAN_STARTING = /\Ayou have at least (?<amount>\d+|\w+) life more than your starting life total\z/
      # "you've gained 3 or more life this turn".
      GAINED_LIFE = /\Ayou've gained (?<amount>\d+|\w+) or more life this turn\z/
      # "you've drawn three or more cards this turn" (Kami of Jealous Thirst).
      DRAWN_CARDS = /\Ayou've drawn (?<amount>\d+|\w+) or more cards this turn\z/
      # "you've paid or lost four or more {E} this turn" (Izzet Generatorium).
      ENERGY_PAID = /\Ayou've paid or lost (?<amount>\d+|\w+) or more \{E\} this turn\z/
      # "~ has three or more time counters on it" / "~ has a divinity counter on it" (one or more).
      COUNTERS = %r{\A(?:~|it) has (?:(?<amount>\d+|\w+) or more|an?) (?<counter>[\w+/-]+) counters? on it\z}
      # "you control seven or more lands with different names" (The Necrobloom), "... ten or more Gates with different
      # names" (Maze's End).
      DIFFERENT_LAND_NAMES = /\Ayou control (?<amount>\d+|\w+) or more (?<types>#{Count::TYPE}) with different names\z/
      # "there are five colors among permanents you control" (Puca's Eye).
      COLORS_AMONG = /\Athere are (?<amount>\d+|\w+) colors among permanents you control\z/
      # "you attacked with three or more Merfolk this turn" (Deepway Navigator).
      ATTACKED_WITH = /\Ayou attacked with (?<amount>\d+|\w+) or more (?<types>[A-Z]\w+) this turn\z/
      # "there is an Elf card in your graveyard" (Lys Alana Dignitary).
      GRAVEYARD_TYPE_CARD = /\Athere is an? (?<type>[A-Z]\w+) card in your graveyard\z/
      # "there are thirteen or more creatures on the battlefield" (Blasphemous Edict): every player's permanents.
      ON_BATTLEFIELD = /\Athere are (?<amount>\d+|\w+) or more (?<types>creatures|artifacts|enchantments|lands|planeswalkers|permanents) on the battlefield\z/
      SELF = {
        "an opponent controls a multicolored permanent" => "battlefield.not_controlled_by(controller).any?(&:multi_colored?)",
        "~ is a creature" => "source.creature?",
        "you cast it" => "source.cast?",
        "it isn't your main phase" => "!(game.current_turn.active_player == controller && game.current_turn.main_phase?)",
        "~ is tapped" => "source.tapped?",
        "~ is untapped" => "source.untapped?",
        "an opponent lost life this turn" => "opponent_lost_life_this_turn?",
        "~ is equipped" => 'source.attachments.any? { _1.type?("Equipment") }',
        "~ is enchanted" => 'source.attachments.any? { _1.type?("Aura") }',
        "a creature died this turn" => "creature_died_this_turn?",
        "a creature entered the battlefield under your control this turn" => "creature_entered_this_turn?",
        "another creature entered the battlefield under your control this turn" => "creature_entered_this_turn?(except: source)",
        "a creature is attacking you" => "game.current_turn.attacks.any? { _1.target == controller }",
        "~ is attacking" => "source.attacking?",
        "it's attacking" => "source.attacking?",
        "~ is modified" => "source.modified?",
        "it's modified" => "source.modified?"
      }.freeze

      # "you attacked this turn" (raid): one of your creatures was declared as an attacker.
      ATTACKED_THIS_TURN = "attacked_this_turn?"

      # "any player controls a black permanent" (Knight of Grace).
      ANY_PLAYER_COLOR = /\Aany player controls an? (?<color>white|blue|black|red|green) permanent\z/

      # "your life total is [at least 10] greater than your starting life total" (Elenda, Saint of Dusk).
      ABOVE_STARTING_LIFE = /\Ayour life total is (?:at least (?<amount>\d+|\w+) )?greater than your starting life total\z/

      # "you control a creature with power 4 or greater" (ferocious), "you control another creature with power 4 or
      # greater" (Nessian Hornbeetle).
      POWER = /\Ayou control (?:a|(?<another>another)) creature with power (?<amount>\d+|\w+) or greater\z/
      # "creatures you control have total power 8 or greater" (formidable, Surrak, the Hunt Caller).
      TOTAL_POWER = /\Acreatures you control have total power (?<amount>\d+|\w+) or greater\z/

      def self.parse(text)
        if (m = ANY_PLAYER_COLOR.match(text))
          "game.battlefield.permanents.any? { _1.colors.include?(:#{m[:color]}) }"
        elsif (m = ABOVE_STARTING_LIFE.match(text))
          m[:amount] ? "controller.life >= controller.starting_life + #{Number.parse(m[:amount])}" : "controller.life > controller.starting_life"
        elsif (m = POWER.match(text))
          "controller.creatures#{'.except(source)' if m[:another]}.any? { _1.power >= #{Number.parse(m[:amount])} }"
        elsif (m = TOTAL_POWER.match(text))
          "controller.creatures.sum(&:power) >= #{Number.parse(m[:amount])}"
        elsif (m = DIFFERENT_LAND_NAMES.match(text))
          "#{permanents(singular(m[:types]))}.map(&:name).uniq.count >= #{Number.parse(m[:amount])}"
        elsif (m = COLORS_AMONG.match(text))
          "controller.colors_among_permanents >= #{Number.parse(m[:amount])}"
        elsif (m = ATTACKED_WITH.match(text))
          "game.current_turn.events.count { |e| e.is_a?(Events::CreatureAttacked) && e.attacker.controller == controller && e.attacker.type?(#{singular(m[:types]).inspect}) } >= #{Number.parse(m[:amount])}"
        elsif (m = GRAVEYARD_TYPE_CARD.match(text))
          "#{Count.graveyard_cards(m[:type])}.any?"
        elsif (m = ON_BATTLEFIELD.match(text))
          "game.battlefield.#{m[:types]}.count >= #{Number.parse(m[:amount])}"
        elsif (m = ONE.match(text))
          "#{permanents(m[:type])}#{'.except(source)' if m[:another]}.any?"
        elsif (m = MANY.match(text))
          "#{permanents(singular(m[:types]))}.count >= #{Number.parse(m[:amount])}"
        elsif (m = MANY_EITHER.match(text))
          "(#{permanents(singular(m[:a]))}.to_a | #{permanents(singular(m[:b]))}.to_a).count >= #{Number.parse(m[:amount])}"
        elsif (m = NONE.match(text))
          "#{permanents(singular(m[:types]))}#{'.except(source)' if m[:other]}.none?"
        elsif (m = LIFE.match(text))
          life(m)
        elsif (m = LIFE_MORE_THAN_STARTING.match(text))
          "controller.life >= controller.starting_life + #{Number.parse(m[:amount])}"
        elsif (m = GRAVEYARD.match(text))
          "#{Count.graveyard_cards(m[:type])}.count >= #{Number.parse(m[:amount])}"
        elsif (m = GAINED_LIFE.match(text))
          "game.current_turn.events.select { |e| e.is_a?(Events::LifeGain) && e.player == controller }.sum(&:life) >= #{Number.parse(m[:amount])}"
        elsif (m = DRAWN_CARDS.match(text))
          "game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == controller } >= #{Number.parse(m[:amount])}"
        elsif (m = ENERGY_PAID.match(text))
          "game.current_turn.energy_paid_by_player(controller) >= #{Number.parse(m[:amount])}"
        elsif (m = COUNTERS.match(text))
          counters(m)
        elsif (m = /\Ait's (?<not>not )?your turn\z/.match(text))
          "game.current_turn.active_player #{m[:not] ? '!=' : '=='} controller"
        elsif text.match?(/\Ayou have no cards in hand\z/)
          "controller.hand.empty?"
        elsif text == "you attacked this turn"
          ATTACKED_THIS_TURN
        elsif (m = /\A(?:it|~) (?<was>was|wasn't) an? (?<type>[A-Z][\w-]*)\z/.match(text))
          # "When ~ dies, if it wasn't a Demon, ..." (Infernal Vessel): the permanent as it last existed.
          "#{'!' if m[:was] == "wasn't"}source.type?(#{m[:type].inspect})"
        elsif (m = %r{\A(?:it|~) had (?<amount>an?) (?<counter>[\w+/-]+) counter on it\z}.match(text))
          # "When ~ dies, if it had a revival counter on it, ..." (Nine-Lives Familiar): last known counters.
          counters(m)
        else
          SELF[text] || both(text)
        end
      end

      # "there is an Elf card in your graveyard and ~ has a -1/-1 counter on it" (Creakwood Safewright): each side is a
      # condition of its own.
      def self.both(text)
        parts = text.split(" and ", 2)
        return unless parts.size == 2

        first, second = parts.map { parse(_1) }
        "(#{first}) && (#{second})" if first && second
      end

      # nil for a counter type Magic::Counters doesn't know.
      def self.counters(match)
        counter = Magic::Counters[match[:counter].downcase].name.split("::").last
        "source.counters.of_type(Counters::#{counter}).count >= #{Number.parse(match[:amount] || 'a')}"
      rescue RuntimeError => e
        raise unless e.message.start_with?("Unknown counter type")
      end

      def self.life(match)
        comparison = "#{match[:cmp] == 'more' ? '>=' : '<='} #{Number.parse(match[:amount])}"
        match[:who] == "you have" ? "controller.life #{comparison}" : "game.opponents(controller).any? { _1.life #{comparison} }"
      end

      def self.permanents(type) = Count.collection("controller", Count::YOUR_PERMANENTS, type, all: "controller.permanents")

      NONCREATURE_SUBTYPES = %w[Food Treasure Clue Blood Map Powerstone Gold Junk Shrine Vehicle Aura Saga].freeze

      # "creatures" -> "creature", "Elves" -> "Elf", "Equipment" stays.
      def self.singular(word)
        return word if Count::YOUR_PERMANENTS.key?(word.downcase)

        plural = word.downcase.delete_suffix("s")
        return plural if Count::YOUR_PERMANENTS.key?(plural)
        return Magic::Types::Lands::Gate if plural.capitalize == Magic::Types::Lands::Gate
        return plural.capitalize if %w[plains island swamp mountain forest].include?(plural)
        return word.capitalize if word.downcase == "plains"
        # Artifact and enchantment subtypes ("Food you control", "Shrines you control").
        return word.delete_suffix("s") if NONCREATURE_SUBTYPES.include?(word.delete_suffix("s"))

        CreatureType.singular(word)
      end
    end
  end
end
