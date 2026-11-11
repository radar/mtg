# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When ~ dies, if it had a -1/-1 counter on it, return it to the battlefield under its owner's control and it
      # loses all abilities." (Retched Wretch). The permanent that died still knows its counters (last known
      # information). If the trigger runs before the card reaches the graveyard, it waits for it there, as DeathReturn does.
      class DiesReturnWithCounterLosesAbilities
        include Rule

        LINE = /\AWhen ~ dies, if it had an? -1\/-1 counter on it, return it to the battlefield under its owner's control and it loses all abilities\.?\z/i

        def self.parse(line)
          new if LINE.match(line)
        end

        def kinds = %i[creature]
        def hook = :death_triggers
        def class_base_name = "ReturnLosingAbilitiesTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::Death
              def should_perform?
                actor.counters.of_type(Counters::Minus1Minus1).any? && !actor.token? && !actor.copy?
              end

              def call
                card = actor.card
                come_back = lambda do |zone|
                  permanent = Permanent.put_onto_battlefield(game: game, card: card, owner: card.owner, from_zone: zone)
                  permanent.lose_all_abilities!
                end

                return come_back.call(card.zone) if card.zone&.graveyard?

                OnCardMoved.listen(game: game, card: card) { |zone| come_back.call(zone) if zone.graveyard? }
              end
            end
          RUBY
        end
      end
    end
  end
end
