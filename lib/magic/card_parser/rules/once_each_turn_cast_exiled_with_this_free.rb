# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Once each turn, you may cast a spell with mana value less than or equal to the number of Elves and Faeries you
      # control from among cards exiled with ~ this turn without paying its mana cost." (Maralen, Fae Ascendant.) A
      # static ability permits the free cast from exile (`Permanent#exiled_with_this_this_turn?` tracks the cards), and
      # a `SpellCast` handler spends the once-each-turn allowance.
      class OnceEachTurnCastExiledWithThisFree
        include Rule

        LINE = /\AOnce each turn, you may cast a spell with mana value less than or equal to the number of (?<what>[\w ]+?) you control from among cards exiled with ~ this turn without paying its mana cost\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          count = Count.parse("#{m[:what]} you control", this: Effect::THIS) or return
          new(count)
        end

        def initialize(count)
          @count = count
        end

        def kinds = Rule::PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::SpellCast"
        def class_base_name = "FreeCastUsed"

        def body_source
          <<~RUBY
            class FreeCastPermission < StaticAbility
              def permits_casting_from_exile?(card, player)
                player == controller && !card.land? && !@source.triggered_once_this_turn?(:free_cast) &&
                  @source.exiled_with_this_this_turn?(card) && card.mana_value <= #{@count}
              end

              def free_cast_from_exile?(card, player) = permits_casting_from_exile?(card, player)
            end

            def static_abilities = super + [FreeCastPermission]
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform? = event.player == controller && actor.exiled_with_this_this_turn?(event.spell)

              def call
                actor.trigger_once_this_turn!(:free_cast)
              end
            end
          RUBY
        end
      end
    end
  end
end
