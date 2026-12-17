module Magic
  module Cards
    # "Choose one or more — Exile all artifacts. Exile all creatures. Exile all enchantments. Exile all graveyards."
    # Nothing is targeted: each chosen mode exiles everything of its kind as it resolves.
    class Farewell < Sorcery
      card_name "Farewell"
      cost generic: 4, white: 2

      class ExileArtifacts < Mode
        def resolve!
          Permanent.move_together(game.battlefield.permanents.by_any_type(T::Artifact)) { exile_target(_1) }
        end
      end

      class ExileCreatures < Mode
        def resolve!
          Permanent.move_together(game.battlefield.creatures) { exile_target(_1) }
        end
      end

      class ExileEnchantments < Mode
        def resolve!
          Permanent.move_together(game.battlefield.permanents.enchantments) { exile_target(_1) }
        end
      end

      class ExileGraveyards < Mode
        def resolve!
          game.graveyard_cards.to_a.each { |card| exile_target(card) }
        end
      end

      choose_modes 1..4
      modes ExileArtifacts, ExileCreatures, ExileEnchantments, ExileGraveyards
    end
  end
end
