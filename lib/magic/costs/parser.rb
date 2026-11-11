module Magic
  module Costs
    class Parser
      attr_reader :source, :costs

      TAP_COUNTS = { "two" => 2, "three" => 3, "four" => 4, "five" => 5, "six" => 6, "seven" => 7, "eight" => 8, "nine" => 9, "ten" => 10 }.freeze

      def self.parse(source:, costs:)
        new(source:, costs:).parse
      end

      def initialize(source:, costs:)
        @source = source
        @costs = costs.split(",").map(&:strip)
      end

      def parse
        @costs.map do |cost|
          case cost
          when "{T}"
            SelfTap.new(source)
          when /\A(?:\{[^}]+\})+\z/
            Mana.new(Costs::Parsers::Mana.parse(cost))
          when /\ASacrifice (?<amount>ten) nonland permanents\z/
            SacrificeNonlandPermanents.new(source, amount: 10)
          when /\ASacrifice six (?<name>Blood) tokens\z/
            SacrificeNamedPermanents.new(source, amount: 6, name: Regexp.last_match(:name))
          when /Sacrifice a creature with defender/
            Sacrifice.new(source, source.controller.creatures.select(&:defender?))
          when /\ASacrifice another creature or enchantment\z/
            SacrificeAnother.new(source, source.controller.permanents.select { (_1.creature? || _1.enchantment?) && _1 != source })
          when /\ASacrifice another artifact or creature\z/
            SacrificeAnother.new(source, source.controller.permanents.select { (_1.artifact? || _1.creature?) && _1 != source })
          when /Sacrifice another creature/
            SacrificeAnother.new(source, source.controller.creatures.reject { _1 == source })
          when /Sacrifice a Snail/
            Sacrifice.new(source, source.controller.permanents.select { _1.type?("Snail") })
          when /Sacrifice a token/
            Sacrifice.new(source, source.controller.permanents.select(&:token?))
          when /Sacrifice a creature/
            # TODO: Make this target only creatures controlled by player
            Sacrifice.new(source, source.controller.creatures)
          when /\ASacrifice an artifact\z/
            Sacrifice.new(source, source.controller.permanents.select(&:artifact?))
          when /\ASacrifice an enchantment\z/
            Sacrifice.new(source, source.controller.permanents.select(&:enchantment?))
          when /\ASacrifice a land\z/
            Sacrifice.new(source, source.controller.lands)
          when /\AReturn two lands you control to their owner's hand\z/
            ReturnLands.new(source, 2)
          when /\AReturn an? (?<type>[A-Z][\w-]*) you control to its owner's hand\z/
            ReturnCreatureType.new(source, $~[:type])
          when /\ASacrifice a Treasure\z/
            Sacrifice.new(source, source.controller.permanents.select { _1.type?("Treasure") })
          when /\ASacrifice a Food\z/
            Sacrifice.new(source, source.controller.permanents.select { _1.type?("Food") })
          when /\ASacrifice an? (?<type>Plains|Island|Swamp|Mountain|Forest)\z/
            land_type = $~[:type]
            Sacrifice.new(source, source.controller.lands.select { _1.type?(land_type) })
          when /\ASacrifice a Room\z/
            Sacrifice.new(source, source.controller.rooms)
          when /\ASacrifice another (?<type>[A-Z][\w-]*)\z/
            # "Sacrifice another Goblin": a creature of that type other than the source.
            SacrificeAnother.new(source, source.controller.creatures.by_type($~[:type]).reject { _1 == source })
          when /\ASacrifice an? (?<type>[A-Z][\w-]*)\z/
            # "Sacrifice an Elf": a creature of that type, which may be the source itself.
            Sacrifice.new(source, source.controller.creatures.by_type($~[:type]))
          when /\ARemove (?<amount>\d+) (?<type>[\w+\/-]+) counters? from {this}\z/
            RemoveCounter.new(source, Counters[$~[:type].downcase], amount: $~[:amount].to_i)
          when /\APut an? (?<type>[\w+\/-]+) counter on {this}\z/
            AddCounter.new(counter_type: Counters[$~[:type].downcase], target: source)
          when /\ABlight (?<amount>\d+)\z/
            Blight.new(source, amount: $~[:amount].to_i)
          when /\ATap an untapped creature you control\z/
            MultiTap.new(1) { source.controller.creatures.untapped }
          when /\ATap another untapped creature you control\z/
            MultiTap.new(1) { source.controller.creatures.untapped.reject { _1 == source } }
          when /\ATap (?<count>#{TAP_COUNTS.keys.join('|')}) untapped creatures you control\z/
            MultiTap.new(TAP_COUNTS.fetch($~[:count])) { tappable(source.controller.creatures.untapped) }
          when /\ATap (?<count>#{TAP_COUNTS.keys.join('|')}) untapped (?<type>[A-Z][a-z]+?)s you control\z/
            type = $~[:type] == "Elve" ? "Elf" : $~[:type]
            MultiTap.new(TAP_COUNTS.fetch($~[:count])) { tappable(source.controller.creatures.untapped.by_type(type)) }
          when /\APay (?<amount>\d+) life\z/i
            PayLife.new(source, amount: $~[:amount].to_i)
          when /\APay (?<energy>(?:\{E\})+)\z/
            PayEnergy.new(source, amount: $~[:energy].scan("{E}").size)
          when /\APay X {E}\z/
            PayEnergyX.new(source)
          when /\AReturn {this} to its owner's hand\z/
            SelfReturn.new(source)
          when /Sacrifice {this}/
            SelfSacrifice.new(source)
          when /Exile {this}/
            SelfExile.new(source)
          when /\ADiscard {this}\z/
            SelfDiscard.new(source)
          when /\ADiscard another card named {this}\z/
            Discard.new(source.controller, ->(card) { card.name == source.name })
          when /\ADiscard your hand\z/
            DiscardHand.new(source)
          when /\ADiscard an? (?<type>land|creature|artifact|enchantment|instant|sorcery) card\z/i
            type = $~[:type].downcase
            Discard.new(source.controller, ->(card) { card.type?(type.capitalize) })
          when /Discard a card/
            Discard.new(source.controller)
          when "Forage"
            Forage.new(source)
          when /\AExile (?<count>\w+) cards from your graveyard\z/
            ExileFromGraveyard.new(source, count: %w[zero one two three four five six seven eight nine ten].index($~[:count]))
          else
            raise "Unknown cost: #{cost}"
          end
        end
      end

      private

      # "{T}, Tap ten untapped Elves you control" (Lathril): the source is tapped for {T}, so it isn't one of the ten.
      def tappable(permanents)
        @costs.include?("{T}") ? permanents.reject { _1 == source } : permanents
      end
    end
  end
end
