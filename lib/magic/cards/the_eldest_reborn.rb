module Magic
  module Cards
    TheEldestReborn = Saga("The Eldest Reborn") do
      cost generic: 4, black: 1
    end

    class TheEldestReborn < Saga
      class Chapter1 < Saga::ChapterAbility
        class SacrificeChoice < Magic::Choice::SimultaneousSacrifice
          def prompt = "Sacrifice a creature or planeswalker."
          def ask_for_single? = true
          def choices = player.permanents.by_any_type("Creature", "Planeswalker")
        end

        def resolve!
          SacrificeChoice.each_player(actor: actor, players: game.opponents(controller))
        end
      end

      class Chapter2 < Saga::ChapterAbility
        def resolve!
          game.opponents(controller).each { |opponent| game.add_choice(Magic::Choice::Discard.new(player: opponent)) }
        end
      end

      class Chapter3 < Saga::ChapterAbility
        class TargetChoice < Magic::Choice::Targeted
          def prompt = "Put target creature or planeswalker card from a graveyard onto the battlefield under your control."

          def choices
            game.graveyard_cards.by_any_type("Creature", "Planeswalker")
          end

          def choice_amount = 1

          def resolve!(target:)
            reanimate target, controller: controller
          end
        end

        def resolve!
          choice = TargetChoice.new(actor: actor)
          game.add_choice(choice) if choice.choices.any?
        end
      end

      def chapters
        [Chapter1, Chapter2, Chapter3]
      end
    end
  end
end
