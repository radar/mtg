module Magic
  module Cards
    RoadsGoEverEverOn = Saga("Roads Go Ever, Ever On") do
      cost generic: 1, white: 1
    end

    class RoadsGoEverEverOn < Saga
      # "Search your library for up to two basic Plains cards, exile them, then shuffle."
      class ExilePlainsChoice < Magic::Choice::SearchLibrary
        def initialize(actor:)
          super(actor: actor, to_zone: :exile, upto: 2,
                filter: ->(card) { card.any_type?("Plains") },
                prompt: "Search your library for up to two basic Plains cards. Exile them.")
        end

        def resolve!(targets:)
          raise ArgumentError, "can search for at most #{upto} cards, got #{targets.size}" if targets.size > upto

          targets.each { |card| actor.exile_with_this!(card) }
          controller.shuffle!
          gain_life(2)
        end

        def decline!
          resolve!(targets: [])
        end
      end

      # "Put a card exiled with this Saga into its owner's hand."
      class ReturnExiledChoice < Magic::Choice::Targeted
        def targets? = false

        def choices = actor.exiled_cards.select { |card| card.zone&.exile? }

        def choice_amount = 1

        def resolve!(target:)
          target.move_to_hand!
        end
      end

      # "Whenever you attack this turn, target creature you control gets +1/+1 until end of turn for each Plains you
      # control." A game-level listener (the Saga is sacrificed once this chapter resolves) that removes itself at the
      # end of the turn.
      class AttackTrigger < TriggeredAbility
        class PumpChoice < Magic::Choice::Targeted
          def choices = controller.creatures

          def choice_amount = 1

          def resolve!(target:)
            plains = controller.permanents.count { |permanent| permanent.type?("Plains") }
            pump(target, plains, plains)
          end
        end

        def should_perform? = event.active_player == controller && event.attacks.any?
        def target_choice = PumpChoice.new(actor: actor)
      end

      class Chapter1 < Saga::ChapterAbility
        def resolve!
          actor.game.add_choice(ExilePlainsChoice.new(actor: actor))
        end
      end

      class ReturnChapter < Saga::ChapterAbility
        def resolve!
          choice = ReturnExiledChoice.new(actor: actor)
          actor.game.add_choice(choice) if choice.choices.any?
        end
      end

      class Chapter2 < ReturnChapter; end
      class Chapter3 < ReturnChapter; end

      class Chapter4 < Saga::ChapterAbility
        def resolve!
          actor.game.add_delayed_trigger(source: actor, event_class: Events::FinalAttackersDeclared, trigger_class: AttackTrigger)
        end
      end

      def chapters = [Chapter1, Chapter2, Chapter3, Chapter4]
    end
  end
end
