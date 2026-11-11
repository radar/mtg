# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "When that creature dies this turn, exile a number of cards from the top of your library equal to its power,
      # then choose a card exiled this way. Until the end of your next turn, you may play that card." (End-Blaze
      # Epiphany.) The three sentences are one effect (`SPAN` keeps them together in EffectList). Like
      # `WhenTargetDiesThisTurn`, it is a delayed trigger on `Events::CreatureDied` that watches the earlier target.
      # Its power is read from the dead permanent. The player picks one exiled card (`Choice::PlayOneOfExiled` with
      # `until_next_turn: true`); the rest stay exiled and unplayable.
      class DiesExilePowerCardsPlayOneUntilNextTurn < Data.define
        include Effect

        SPAN = /When that creature dies this turn, exile a number of cards from the top of your library equal to its power, then choose a card exiled this way\. Until the end of your next turn, you may play that card\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def earlier_target? = true

        def definitions
          <<~RUBY
            class TargetDiesTrigger < TriggeredAbility
              def should_perform?
                event.permanent == watched
              end

              def call
                exiled = controller.library.first(event.permanent.power).to_a.each { |card| exile_target card }
                return if exiled.empty?

                game.add_choice(Magic::Choice::PlayOneOfExiled.new(actor: actor, cards: exiled, until_next_turn: true))
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            watched = target
            trigger_class = Class.new(TargetDiesTrigger) { define_method(:watched) { watched } }
            game.add_delayed_trigger(source: #{THIS}, event_class: Events::CreatureDied, trigger_class:)
          RUBY
        end
      end
    end
  end
end
