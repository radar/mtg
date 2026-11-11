# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Search your library for a creature card with mana value X or less, reveal it, put it into your hand, then
      # shuffle. If ~'s additional cost was paid and the revealed card is the chosen type, put that card onto the
      # battlefield instead of putting it into your hand." (Celestial Reunion.) The additional cost is
      # `Costs::OptionalBeholdChosenType` (Rules::BeholdCost). The chosen type is read when the spell resolves,
      # because the search is a choice that outlives the cost's `reset!`.
      class SearchCreatureOntoBattlefieldIfChosenTypeBeheld < Data.define(:limit)
        include Effect

        SPAN = /Search your library for a creature card with mana value (?<limit>\w+) or less, reveal it, put it into your hand, then shuffle\. If (?:~|this spell)'s additional cost was paid and the revealed card is the chosen type, put that card onto the battlefield instead of putting it into your hand\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          # A bare X is the spell's {X}, which `Cast#resolve!` passes in as `value_for_x`.
          limit = m[:limit] == "X" && !Number.x_bound? ? "value_for_x" : Number.parse(m[:limit])
          new(limit:)
        end

        def uses_x? = limit == "value_for_x"

        def definitions
          <<~RUBY
            class SearchChoice < Magic::Choice::SearchLibrary
              def initialize(actor:, limit:, chosen_type:)
                @chosen_type = chosen_type
                super(actor: actor, filter: ->(card) { card.creature? && card.mana_value <= limit }, to_zone: :hand, reveal: true)
              end

              def resolve!(target: nil, targets: [])
                targets = [target] if target
                raise ArgumentError, "can search for at most 1 card, got \#{targets.size}" if targets.size > 1

                targets.each do |card|
                  reveal_cards [card]
                  if @chosen_type && card.type?(@chosen_type)
                    card.resolve!
                  else
                    card.move_to_hand!
                  end
                end
                chooser.shuffle!
              end
            end
          RUBY
        end

        def resolve_call
          "game.add_choice(SearchChoice.new(actor: #{THIS}, limit: #{limit}, chosen_type: #{THIS}.kicker_cost.chosen_type))"
        end
      end
    end
  end
end
