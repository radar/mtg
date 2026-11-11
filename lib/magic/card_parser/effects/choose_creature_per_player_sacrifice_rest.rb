# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "For each player, you choose a creature that player controls. Then each player sacrifices all other creatures
      # they control that don't share a creature type with the chosen creature they control." (Winnowing.) The picks
      # are a chain of Choice::ChooseCreaturePerPlayerKeepSharingTypes, one per player with creatures.
      class ChooseCreaturePerPlayerSacrificeRest < Data.define
        include Effect

        LINE = /\AFor each player, you choose a creature that player controls\. Then each player sacrifices all other creatures they control that don't share a creature type with the chosen creature they control\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          <<~RUBY
            players = game.players.select { _1.creatures.any? }
            game.choices.add(Magic::Choice::ChooseCreaturePerPlayerKeepSharingTypes.new(actor: #{THIS}, players:)) if players.any?
          RUBY
        end
      end
    end
  end
end
