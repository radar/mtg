# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add {W} or {U}." / "{T}: Add {R}, {G}, or {W}." / "{T}: Add one mana
      # of any color." / "...of any color in your commander's color identity."
      # The player picks the colour when activating.
      #
      # "{T}, Pay {E}: Add one mana of any color." adds an energy cost to the tap.
      class TapForManaChoice < Data.define(:colors, :extra_cost)
        include Rule

        SYMBOL = /\{[WUBRGC]\}/
        # "{T}:" or "{T}, Pay {E}:" (the extra cost is captured without its comma).
        TAP = /\{T\}(?:, (?<extra>Pay (?:\{E\})+))?: /
        LINE = /\A#{TAP}Add (?<symbols>#{SYMBOL}(?:, #{SYMBOL})*,? or #{SYMBOL})\.?\z/
        ANY_COLOR = /\A#{TAP}Add one mana of any color\.?\z/
        COMMANDER_COLORS = /\A#{TAP}Add one mana of any color in your commander's color identity\.?\z/
        # "{T}: Add one mana of the chosen color." (Heraldic Banner): the colour `Rules::ChooseColor` stored on the card.
        CHOSEN_COLOR = /\A#{TAP}Add one mana of the chosen color\.?\z/

        def self.parse(line)
          if (m = ANY_COLOR.match(line)) then return new(colors: [:all], extra_cost: m[:extra]) end
          if (m = CHOSEN_COLOR.match(line)) then return new(colors: [:chosen], extra_cost: m[:extra]) end
          if (m = COMMANDER_COLORS.match(line)) then return new(colors: [:commander], extra_cost: m[:extra]) end
          return unless (m = LINE.match(line))

          new(colors: m[:symbols].scan(SYMBOL).flat_map { ManaCost.parse(_1).keys }, extra_cost: m[:extra])
        end

        def initialize(colors:, extra_cost: nil) = super

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          # Any colour in the controller's commander's colour identity.
          choices = case colors
                    when [:commander] then "def choices = controller.commander.color_identity"
                    when [:chosen] then "def choices = [source.card.chosen_color].compact"
                    else "choices #{colors.map(&:inspect).join(', ')}"
                    end
          costs = extra_cost ? "costs #{"{T}, #{extra_cost}".inspect}\n  " : ""
          <<~RUBY
            class #{name} < Magic::TapManaAbility
              #{costs}#{choices}
            end
          RUBY
        end
      end
    end
  end
end
