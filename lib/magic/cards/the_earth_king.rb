module Magic
  module Cards
    TheEarthKing = Creature("The Earth King") do
      cost generic: 3, green: 1
      legendary_creature_type "Human Noble Ally"
      power 2
      toughness 2
    end

    class TheEarthKing < Creature
      BearToken = Token.create "Bear" do
        creature_type "Bear"
        colors :green
        power 4
        toughness 4
      end

      # "When The Earth King enters, create a 4/4 green Bear creature token."
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def should_perform?
          event.permanent == actor
        end

        def call
          create_token(token: TheEarthKing::BearToken)
        end
      end

      class LandSearch < Magic::Choice::SearchLibrary
        def initialize(actor:, amount:)
          super(actor: actor, to_zone: :battlefield, enters_tapped: true, upto: amount, filter: Filter[:basic_lands],
                prompt: "Search your library for up to #{amount} basic land cards. They enter the battlefield tapped.")
        end
      end

      # "Whenever one or more creatures you control with power 4 or greater attack, search your library for up to
      # that many basic land cards, put them onto the battlefield tapped, then shuffle."
      # "That many" is the attackers that met the condition when the ability triggered. They are recorded then, so a
      # power change before it resolves doesn't alter the count.
      class BigAttackersTrigger < TriggeredAbility
        attr_reader :attackers

        def trigger!
          @attackers = event.attacks.map(&:attacker).select { _1.controller == controller && _1.power >= 4 }
          @attackers.any?
        end

        def call
          game.add_choice(LandSearch.new(actor: actor, amount: attackers.count))
        end
      end

      def etb_triggers = [EntersTrigger]
      def event_handlers = super.merge(Events::FinalAttackersDeclared => BigAttackersTrigger)
    end
  end
end
