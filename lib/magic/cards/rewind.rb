module Magic
  module Cards
    Rewind = Instant("Rewind") do
      cost generic: 2, blue: 2
    end

    class Rewind < Instant
      # "Untap up to four lands."
      class Choice < Magic::Choice
        def target_choices
          game.battlefield.lands
        end

        def choice_amount = 0..4

        def resolve!(targets:)
          targets.first(4).each(&:untap!)
        end
      end

      def target_choices
        game.stack
      end

      def resolve!(target:)
        counter_spell(target)

        game.choices.add(Choice.new(actor: self))

        super()
      end
    end
  end
end
