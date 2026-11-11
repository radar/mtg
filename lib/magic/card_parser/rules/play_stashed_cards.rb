# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "During your turn, you may play cards you don't own with stash counters on them from exile, and mana of any type
      # can be spent to cast those spells." (Tinybones, Bauble Burglar): a static ability answering
      # `permits_casting_from_exile?` (spells and lands, see `Action#in_permitted_zone?`) and `any_mana_type_for?` for
      # exiled cards with `Card#stash_counter` that the controller doesn't own, on the controller's turn.
      class PlayStashedCards < Data.define
        include Rule

        LINE = /\ADuring your turn, you may play cards you don't own with stash counters on them from exile, and mana of any type can be spent to cast those spells\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PlayStashedCards"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def stashed?(card, player)
                player == controller && game.current_turn.active_player == controller &&
                  card.zone&.exile? && card.stash_counter && card.owner != controller
              end

              def permits_casting_from_exile?(card, player) = stashed?(card, player)

              def any_mana_type_for?(card, player) = stashed?(card, player)
            end
          RUBY
        end
      end
    end
  end
end
