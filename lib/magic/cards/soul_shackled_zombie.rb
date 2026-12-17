module Magic
  module Cards
    SoulShackledZombie = Creature("Soul-Shackled Zombie") do
      cost generic: 3, black: 1
      creature_type("Zombie")
      power 4
      toughness 2
    end

    class SoulShackledZombie < Creature
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def choices
            game.graveyard_cards
          end

          def choice_amount = 0..2

          # "up to two target cards from a single graveyard": checked as the targets are announced.
          def targets_legal?(targets) = targets.map(&:zone).uniq.size <= 1

          def resolve!(targets:)
            raise ArgumentError, "targets must all be in a single graveyard" unless targets_legal?(targets)
            exiled = targets.uniq
            targets.uniq.each { exile_target(_1) }
            if exiled.any?(&:creature?)
              game.opponents(controller).each { lose_life(_1, 2) }
              gain_life(2)
            end
          end
        end

        def target_choice = TargetChoice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
