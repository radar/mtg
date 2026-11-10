# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Each creature spell you cast has emerge. The emerge cost is equal to its mana cost." (Herigast, Erupting
      # Nullkite): a static ability answering `grants_emerge?(card, player)`, which `Actions::Cast#emerge` accepts. The
      # spell is cast normally and the sacrifice reduces its own mana cost by the creature's mana value.
      class GrantEmerge < Data.define
        include Rule

        LINE = /\AEach creature spell you cast has emerge\. The emerge cost is equal to its mana cost\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantEmerge"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def grants_emerge?(card, player) = player == controller && card.creature?
            end
          RUBY
        end
      end
    end
  end
end
