# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Land cards in your graveyard have dredge 2." (The Necrobloom): your graveyard cards of a type can be dredged.
      class GrantDredge < Data.define(:card_type, :amount)
        include Rule

        LINE = /\A(?<type>[A-Z][\w-]*) cards in your graveyard have dredge (?<amount>\d+|\w+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(card_type: m[:type], amount: Number.parse(m[:amount]))
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantDredge"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def dredge_amount(card, player)
                #{amount} if player == controller && card.type?(#{card_type.inspect})
              end
            end
          RUBY
        end
      end
    end
  end
end
