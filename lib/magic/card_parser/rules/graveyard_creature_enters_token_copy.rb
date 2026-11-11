# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever one or more other creatures you control enter, if they entered or were cast from a graveyard, create a
      # token that's a copy of one of them. This ability triggers only once each turn." (Twilight Diviner.) Creatures
      # enter one event at a time, so the first one to enter is the one copied. A spell's card stays in the zone it was
      # cast from until it resolves, so `event.from` is a graveyard whether it entered or was cast from there.
      class GraveyardCreatureEntersTokenCopy < Data.define
        include Rule

        LINE = /\AWhenever one or more other creatures you control enter, if they entered or were cast from a graveyard, create a token that's a copy of one of them\. This ability triggers only once each turn\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def handled_event = "Events::EnteredTheBattlefield"
        def class_base_name = "GraveyardCreatureEntersTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def should_perform?
                another_creature? && under_your_control? && event.from&.graveyard? && !actor.triggered_once_this_turn?(self.class)
              end

              def call
                actor.trigger_once_this_turn!(self.class)
                Permanent.token_copy(game:, owner: controller, card: event.permanent.copiable_card)
              end
            end
          RUBY
        end
      end
    end
  end
end
