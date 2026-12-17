module Magic
  module Cards
    GollumRiddleMaster = Creature("Gollum, Riddle Master") do
      legendary_creature_type "Halfling Horror"
      cost generic: 1, black: 1
      power 3
      toughness 1
    end

    class GollumRiddleMaster < Creature
      # What Gollum remembers: the chosen quality (:odd / :even) and the modes already chosen.
      # Kept on the card so trigger code reaches it through `actor.card`.
      attr_accessor :chosen_parity, :chosen_modes

      class ParityChoice < Magic::Choice
        def prompt = "Choose odd or even."

        def choices = %i[odd even]

        def resolve!(parity:)
          raise ArgumentError, "choose :odd or :even" unless choices.include?(parity)

          actor.card.chosen_parity = parity
          actor.card.chosen_modes = []
        end
      end

      # "As Gollum enters, choose odd or even. (Zero is even.)"
      def entry_choice(permanent) = ParityChoice.new(actor: permanent)

      # "choose one that hasn't been chosen"
      class ModeChoice < Magic::Choice
        MODES = %i[counter drain draw].freeze

        def choices = MODES - (actor.card.chosen_modes || [])

        # Chosen as the trigger is put on the stack (700.2b); it stays chosen even if the ability is countered.
        def mode_chosen!(mode)
          actor.card.chosen_modes = [*actor.card.chosen_modes, mode]
        end

        def resolve!(mode:)
          case mode
          when :counter
            add_counter("+1/+1", to: actor)
          when :drain
            game.opponents(controller).each { |opponent| lose_life(opponent, 2) }
            gain_life(2)
          when :draw
            draw_card
          end
        end
      end

      # "Whenever an opponent casts a spell with mana value of the chosen quality, choose one that hasn't been chosen"
      class SpellCastTrigger < TriggeredAbility::SpellCast
        def should_perform?
          parity = actor.card.chosen_parity
          return false if parity.nil? || event.player == controller

          spell.mana_value.even? == (parity == :even)
        end

        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end


      def event_handlers
        super.merge({ Events::SpellCast => SpellCastTrigger }) { |_, old, new| [*old, *new] }
      end
    end
  end
end
