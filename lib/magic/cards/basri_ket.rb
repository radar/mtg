module Magic
  module Cards
    class BasriKet < Planeswalker
      card_name "Basri Ket"
      type T::Super::Legendary, T::Planeswalker, "Basri"
      loyalty 3

      class Emblem < Magic::Emblem
        def receive_event(event)
          case event
          when Events::BeginningOfCombat
            return unless event.active_player == owner
            game = owner.game

            create_token(token:SoldierToken, controller: owner)

            owner.creatures.each do |creature|
              add_counter("+1/+1", to: creature)
            end
          end
        end
      end

      SoldierToken = Token.create("Soldier") do
        creature_type "Soldier"
        power 1
        toughness 1
        colors :white
      end

      class LoyaltyAbility1 < Magic::LoyaltyAbility
        def loyalty_change = 1
        def description = "Put a +1/+1 counter on up to one target creature. It gains indestructible until end of turn."

        def single_target?
          true
        end

        def resolve!(target:)
          target.add_counter("+1/+1")
          target.grant_indestructible!
        end
      end

      # "Whenever one or more nontoken creatures attack this turn, create that many 1/1 white Soldier creature tokens
      # that are tapped and attacking." "That many" is the nontoken attackers declared, recorded when it triggers.
      class SoldierTokensTrigger < TriggeredAbility
        attr_reader :attackers

        def trigger!
          @attackers = event.attacks.map(&:attacker).reject(&:token?)
          @attackers.any?
        end

        def call
          attackers.count.times do
            create_token(token:SoldierToken, enters_tapped: true, attacking: true)
          end
        end
      end

      class LoyaltyAbility2 < Magic::LoyaltyAbility
        def loyalty_change = -2
        def description = "Whenever one or more nontoken creatures attack this turn, create that many 1/1 white Soldier creature tokens that are tapped and attacking."

        def resolve!
          source.register_turn_trigger(Events::PreliminaryAttackersDeclared, SoldierTokensTrigger)
        end
      end

      class LoyaltyAbility3 < Magic::LoyaltyAbility
        def loyalty_change = -6
        def description = "You get an emblem with \"At the beginning of combat on your turn, create a 1/1 white Soldier creature token, then put a +1/+1 counter on each creature you control.\""

        def resolve!
          game.add_emblem(Emblem.new(game: game, owner: source.controller))
        end
      end

      def loyalty_abilities
        [
          LoyaltyAbility1,
          LoyaltyAbility2,
          LoyaltyAbility3,
        ]
      end
    end
  end
end
