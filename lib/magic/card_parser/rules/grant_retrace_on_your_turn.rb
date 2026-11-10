# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "During your turn, nonland permanent cards in your graveyard have retrace." (Six): during their controller's
      # turn the controller may cast their own nonland permanent cards from the graveyard by discarding a land card
      # in addition to paying their other costs. Uses the `permits_casting_from_graveyard?` and `additional_cost_for`
      # static-ability hooks.
      class GrantRetraceOnYourTurn < Data.define
        include Rule

        LINE = /\ADuring your turn, nonland permanent cards in your graveyard have retrace\.?(?: \(.*\))?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantRetraceOnYourTurn"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def permits_casting_from_graveyard?(card, player)
                castable?(card, player)
              end

              def additional_cost_for(card, player)
                Costs::Discard.new(player, ->(c) { c.land? }) if card.zone&.graveyard? && castable?(card, player)
              end

              private

              def castable?(card, player)
                player == controller && game.current_turn.active_player == player && card.owner == player &&
                  card.permanent? && !card.land?
              end
            end
          RUBY
        end
      end
    end
  end
end
