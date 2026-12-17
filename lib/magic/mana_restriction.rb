module Magic
  # "Spend this mana only to ..." A restriction rides on each unit of restricted mana in
  # `Player#restricted_mana`; `Costs::Mana` only counts a unit toward a payment when
  # `permits?` says so. `use` is what the mana is being spent on: the spell's card when
  # casting, or the source permanent when activating an ability.
  class ManaRestriction
    def permits?(_use)
      raise NotImplementedError, "#{self.class} must implement #permits?(use)"
    end

    # "Spend this mana only to cast a creature spell."
    class CreatureSpells < ManaRestriction
      def permits?(use) = use.is_a?(Magic::Card) && use.creature?
    end

    # "Spend this mana only to cast creature spells with mana value 4 or greater or creature spells with {X} in
    # their mana costs." (Helga, Skittish Seer.)
    class BigOrXCreatureSpells < ManaRestriction
      def permits?(use)
        use.is_a?(Magic::Card) && use.creature? && (use.mana_value >= 4 || use.cost.cost.key?(:x))
      end
    end

    # "Spend this mana only to cast spells with mana value 4 or greater." Only spells (a card
    # being cast), not abilities of a permanent.
    class MinimumManaValue < ManaRestriction
      def initialize(minimum)
        @minimum = minimum
      end

      def permits?(use)
        use.is_a?(Magic::Card) && use.mana_value >= @minimum
      end
    end

    # "Spend this mana only to cast an instant or sorcery spell" (Vodalian Arcanist). Only spells, not abilities.
    class InstantOrSorcerySpell < ManaRestriction
      def permits?(use)
        use.is_a?(Magic::Card) && (use.instant? || use.sorcery?)
      end
    end

    # "Spend this mana only to cast instant, sorcery, Demon, and Spirit spells" (Séance Board). Only spells, not abilities.
    class InstantSorceryDemonOrSpirit < ManaRestriction
      def permits?(use)
        use.is_a?(Magic::Card) && (use.instant? || use.sorcery? || use.type?("Demon") || use.type?("Spirit"))
      end
    end

    # "Spend this mana only to cast a colorless spell or to activate an ability" (Sage of the Unknowable). Any ability
    # counts (`Actions::AbilityUse`: on the battlefield, or from hand or graveyard), but not special actions like suspend.
    class ColorlessSpellOrAbility < ManaRestriction
      def permits?(use)
        (use.is_a?(Magic::Card) && use.colorless?) || use.is_a?(Magic::Actions::AbilityUse)
      end
    end

    # "Spend this mana only to activate abilities." (Cryptic Trilobite): any ability, no spell.
    class Abilities < ManaRestriction
      def permits?(use) = use.is_a?(Magic::Actions::AbilityUse)
    end

    # "Spend this mana only on costs that contain {X}": a spell with {X} in its mana cost, or an ability whose mana cost
    # has {X}.
    class CostsWithX < ManaRestriction
      def permits?(use)
        (use.is_a?(Magic::Card) && use.cost.cost.key?(:x)) || (use.is_a?(Magic::Actions::AbilityUse) && use.x_cost?)
      end
    end

    # "This mana can't be spent to cast a nonartifact spell" (Powerstone). Artifact spells and everything that isn't
    # casting a spell (abilities, unlocking doors, turning face up, suspend) may use it.
    class NotNonartifactSpell < ManaRestriction
      def permits?(use) = !use.is_a?(Magic::Card) || use.artifact?
    end

    # "Spend this mana only to cast a legendary spell" (Plaza of Heroes). Only spells, not abilities.
    class LegendarySpell < ManaRestriction
      def permits?(use)
        use.is_a?(Magic::Card) && use.legendary?
      end
    end

    # "Spend this mana only to turn permanents face up" (Overgrown Zealot).
    class TurnFaceUp < ManaRestriction
      def permits?(use) = use.is_a?(Magic::Actions::TurnFaceUp::Use)
    end

    # "Spend this mana only to cast an enchantment spell, unlock a door, or turn a permanent face up" (Creeping Peeper).
    class EnchantmentDoorOrFaceUp < ManaRestriction
      def permits?(use)
        (use.is_a?(Magic::Card) && use.enchantment?) || use.is_a?(Magic::Actions::UnlockDoor::Use) || use.is_a?(Magic::Actions::TurnFaceUp::Use)
      end
    end

    # "Spend this mana only to cast Room spells and unlock doors" (Smoky Lounge).
    class RoomSpellOrUnlock < ManaRestriction
      def permits?(use)
        (use.is_a?(Magic::Card) && use.is_a?(Magic::Cards::Room)) || use.is_a?(Magic::Actions::UnlockDoor::Use)
      end
    end

    # Path of Ancestry: "When that mana is spent to cast a creature spell that shares a creature type with your
    # commander, scry 1." Not a restriction at all (any spend is allowed), but riding on the mana lets `spent_on` see what
    # it was spent on.
    class ScryForCommanderType < ManaRestriction
      def initialize(source:)
        @source = source
      end

      def permits?(_use) = true

      def spent_on(use, player)
        return unless use.is_a?(Magic::Card) && use.creature?

        shared = player.commanders.any? do |commander|
          (use.types & commander.types).any? { |type| Magic::Types::Creatures.values.include?(type) }
        end
        player.game.choices.add(Magic::Choice::Scry.new(actor: @source)) if shared
      end
    end

    # Mana from a Treasure. Not a restriction (any spend is allowed); it rides on the mana so that spending it can mark
    # the spell as paid for with Treasure mana ("if mana from a Treasure was spent to cast it", Smaug, Wicked Worm).
    class FromTreasure < ManaRestriction
      def permits?(_use) = true

      def spent_on(use, _player)
        use.treasure_mana_spent = true if use.respond_to?(:treasure_mana_spent=)
      end
    end

    # Arena of Glory: "If that mana is spent on a creature spell, it gains haste until end of turn." Not a restriction
    # (any spend is allowed); spending it on a creature spell marks the spell so it gains haste as it resolves.
    # `type:` narrows it to creature spells of a type (Carnelian Orb of Dragonkind: "a Dragon creature spell").
    class HasteForCreatureSpell < ManaRestriction
      def initialize(type: nil)
        @type = type
      end

      def permits?(_use) = true

      def spent_on(use, _player)
        return unless use.is_a?(Magic::Card) && use.creature?
        return if @type && !use.type?(@type)

        use.haste_mana_spent = true
      end
    end

    # Pyromancer's Goggles: "When that mana is spent to cast a red instant or sorcery spell, copy that spell and you may
    # choose new targets for the copy." Not a restriction (any spend is allowed). Spending it on such a spell remembers
    # the spell on the mana's source and gives the source a `TriggeredAbility::CopyWhenManaSpent` for the turn, which
    # copies it once it has been cast.
    class CopyColoredInstantOrSorcery < ManaRestriction
      def initialize(source:, color:)
        @source = source
        @color = color
      end

      def permits?(_use) = true

      def spent_on(use, _player)
        return unless use.is_a?(Magic::Card) && (use.instant? || use.sorcery?) && use.colors.include?(@color)

        TriggeredAbility::CopyWhenManaSpent.remember(@source, use)
      end
    end

    # "Spend this mana only to cast Elemental spells or activate abilities of Elemental sources."
    class OfType < ManaRestriction
      def initialize(type:)
        @type = type
      end

      def permits?(use)
        use.respond_to?(:type?) && use.type?(@type)
      end
    end

    # "Spend this mana only to cast an Angel spell." (Giada, Font of Hope): spells of one type, no abilities.
    class SpellsOfType < ManaRestriction
      def initialize(type:)
        @type = type
      end

      def permits?(use)
        use.is_a?(Magic::Card) && use.type?(@type)
      end
    end

    # "Spend this mana only to cast a spell of the chosen type or activate an ability of a
    # source of the chosen type." `source` is the permanent holding the chosen creature type.
    class ChosenType < ManaRestriction
      def initialize(source:)
        @source = source
      end

      def permits?(use)
        type = @source.chosen_creature_type
        !type.nil? && use.respond_to?(:type?) && use.type?(type)
      end
    end
  end
end
