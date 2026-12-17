module Magic
  module Cards
    VileMutilator = Creature("Vile Mutilator") do
      cost generic: 5, black: 2
      creature_type "Demon"
      keywords :flying, :trample
      power 6
      toughness 5
    end

    class VileMutilator < Creature
      # "As an additional cost to cast this spell, sacrifice a creature or enchantment."
      def additional_costs
        player = controller || owner
        [Costs::Sacrifice.new(self, player.permanents.by_any_type("Creature", "Enchantment"))]
      end

      # "When this creature enters, each opponent sacrifices a nontoken enchantment of their choice,
      # then sacrifices a nontoken creature of their choice."
      # Each opponent chooses in turn order, then the chosen enchantments are sacrificed together (101.4). The
      # creatures follow the same way once the enchantments are gone.
      class SacrificeChoice < Magic::Choice::SimultaneousSacrifice
        def initialize(type: "Enchantment", **args)
          @type = type
          super(**args)
        end

        def prompt = "Sacrifice a nontoken #{@type.downcase}."
        def choices = battlefield.controlled_by(player).by_any_type(@type).nontoken

        def after_sacrifices
          return unless @type == "Enchantment"

          self.class.new(actor:, players: game.opponents(actor.controller), type: "Creature").advance!
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def call
          SacrificeChoice.new(actor:, players: game.opponents(controller)).advance!
        end
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
