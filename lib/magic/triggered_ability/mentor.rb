module Magic
  class TriggeredAbility
    # Mentor (rule 702.134): "Whenever this creature attacks, put a +1/+1 counter on target attacking creature with
    # lesser power." Added by `Permanent` when an attacking creature has the keyword granted (Nyxborn Unicorn's Aura).
    class Mentor < TriggeredAbility
      class CounterChoice < Magic::Choice::Targeted
        attr_reader :mentor

        def initialize(actor:, mentor:)
          super(actor: actor)
          @mentor = mentor
        end

        def choices = battlefield.creatures.attacking.select { _1.power < mentor.power }

        def choice_amount = 1

        def resolve!(target:)
          target.add_counter("+1/+1")
        end
      end

      def should_perform? = event.attacker == actor

      def call
        choice = CounterChoice.new(actor: actor, mentor: actor)
        game.add_choice(choice) if choice.choices.any?
      end
    end
  end
end
