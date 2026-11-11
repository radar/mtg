module Magic
  module Cards
    module Keywords
      class Keyword
      end

      # Battle cry has no handler of its own: a card that grants it supplies the attack trigger.
      BATTLE_CRY = Class.new(Keyword)
      CANT_BE_BLOCKED = Class.new(Keyword)
      CHANGELING = Class.new(Keyword)
      DEATHTOUCH = Class.new(Keyword)
      DEFENDER = Class.new(Keyword)
      DEVOID = Class.new(Keyword)
      DOUBLE_STRIKE = Class.new(Keyword)
      # Exalted: the trigger is `Counters::Exalted::Trigger`, which `Permanent` adds on FinalAttackersDeclared.
      EXALTED = Class.new(Keyword)
      FEAR = Class.new(Keyword)
      FIRST_STRIKE = Class.new(Keyword)
      FLASH = Class.new(Keyword)
      FLYING = Class.new(Keyword)
      HASTE = Class.new(Keyword)
      HEXPROOF = Class.new(Keyword)
      HORSEMANSHIP = Class.new(Keyword)

      class HexproofFrom < Keyword
        attr_reader :color

        def initialize(color)
          @color = color
        end
      end

      # "Hexproof from instants" (Elenda, Saint of Dusk): opponents' spells of that card type can't target it.
      class HexproofFromType < Keyword
        attr_reader :card_type

        def initialize(card_type)
          @card_type = card_type
        end
      end

      # "Hexproof from activated and triggered abilities": opponents' abilities can't target it (spells still can).
      class HexproofFromAbilities < Keyword; end
      INDESTRUCTIBLE = Class.new(Keyword)
      INFECT = Class.new(Keyword)
      INTIMIDATE = Class.new(Keyword)
      LIFELINK = Class.new(Keyword)
      MENACE = Class.new(Keyword)
      # Mentor has no handler of its own: a card that has or grants it supplies the attack trigger (see NyxbornUnicorn).
      MENTOR = Class.new(Keyword)
      AFTERLIFE = Class.new(Keyword)
      # Partner is a deck-building keyword (Commander): it has no effect in a game, so it is a marker only.
      PARTNER = Class.new(Keyword)

      # "Partner with <name>": also a marker only (the tutor trigger is not modelled).
      class PartnerWith < Keyword
        attr_reader :partner_name

        def initialize(partner_name)
          @partner_name = partner_name
        end
      end
      PERSIST = Class.new(Keyword)
      PROWESS = Class.new(Keyword)
      REACH = Class.new(Keyword)
      SHADOW = Class.new(Keyword)
      SHROUD = Class.new(Keyword)
      SKULK = Class.new(Keyword)
      # Split second: while a spell with it is on the stack, nobody can cast spells or activate non-mana abilities.
      SPLIT_SECOND = Class.new(Keyword)
      # Storm: `Actions::Cast#queue_cast_triggers` queues `TriggeredAbility::Storm`, which puts the copies on the stack.
      STORM = Class.new(Keyword)
      TRAMPLE = Class.new(Keyword)
      # Undying: the death trigger is `TriggeredAbility::Undying`, added by `Permanent` for a dying creature with it.
      UNDYING = Class.new(Keyword)
      VIGILANCE = Class.new(Keyword)
      WITHER = Class.new(Keyword)

      # Landwalk of a land subtype, e.g. Landwalk.new("Swamp") for swampwalk.
      class Landwalk < Keyword
        attr_reader :land_type

        def initialize(land_type)
          @land_type = land_type
        end
      end

      class Toxic < Keyword
        attr_reader :amount
        def initialize(amount)
          @amount = amount
        end
      end

      # Annihilator N: `Keywords::Annihilator.new(2)`. The attack trigger is `TriggeredAbility::Annihilator`.
      class Annihilator < Keyword
        attr_reader :amount

        def initialize(amount)
          @amount = amount
        end
      end

      # Bushido N: `Keywords::Bushido.new(1)`. The trigger is `TriggeredAbility::Bushido`, added by `Permanent`.
      class Bushido < Keyword
        attr_reader :amount

        def initialize(amount)
          @amount = amount
        end
      end

      def self.list(*keywords)
        keywords.map do |keyword|
          keyword.is_a?(Keyword) ? keyword : one(keyword)
        end
      end

      def self.one(keyword)
        const_get(keyword.upcase)
      end

      def has_keyword?(keyword)
        if keyword.is_a?(Symbol)
          keyword = Keywords.one(keyword)
        end

        keywords.any? { |kw| kw.is_a?(keyword) } || keywords.include?(keyword)
      end

      def changeling?
        has_keyword?(Keywords::CHANGELING)
      end

      # Devoid (rule 702.114a): a characteristic-defining ability, so the card is colorless in every zone.
      def devoid?
        has_keyword?(Keywords::DEVOID)
      end

      def infect?
        has_keyword?(Keywords::INFECT)
      end

      def hexproof?
        has_keyword?(Keywords::HEXPROOF)
      end

      def hexproof_from?(color)
        keywords.any? { |kw| kw.is_a?(Keywords::HexproofFrom) && kw.color == color }
      end

      # Hexproof from a card type ("instants"): does it stop `source` (a spell's card) targeting this?
      def hexproof_from_type?(source)
        source.respond_to?(:type?) && keywords.any? { |kw| kw.is_a?(Keywords::HexproofFromType) && source.type?(kw.card_type) }
      end

      def flying?
        has_keyword?(Keywords::FLYING)
      end

      def deathtouch?
        has_keyword?(Keywords::DEATHTOUCH)
      end

      def defender?
        has_keyword?(Keywords::DEFENDER)
      end

      def shroud?
        has_keyword?(Keywords::SHROUD)
      end

      def first_strike?
        has_keyword?(Keywords::FIRST_STRIKE)
      end

      def double_strike?
        has_keyword?(Keywords::DOUBLE_STRIKE)
      end

      def vigilant?
        has_keyword?(Keywords::VIGILANCE)
      end

      def lifelink?
        has_keyword?(Keywords::LIFELINK)
      end

      def trample?
        has_keyword?(Keywords::TRAMPLE)
      end

      def indestructible?
        has_keyword?(Keywords::INDESTRUCTIBLE)
      end

      def haste?
        has_keyword?(Keywords::HASTE)
      end

      def flash?
        has_keyword?(Keywords::FLASH)
      end

      def wither?
        has_keyword?(Keywords::WITHER)
      end

      def persist?
        has_keyword?(Keywords::PERSIST)
      end

      def prowess?
        has_keyword?(Keywords::PROWESS)
      end

      def reach?
        has_keyword?(Keywords::REACH)
      end

      def menace?
        has_keyword?(Keywords::MENACE)
      end

      def skulk?
        has_keyword?(Keywords::SKULK)
      end

      def fear?
        has_keyword?(Keywords::FEAR)
      end

      def intimidate?
        has_keyword?(Keywords::INTIMIDATE)
      end

      def shadow?
        has_keyword?(Keywords::SHADOW)
      end

      def horsemanship?
        has_keyword?(Keywords::HORSEMANSHIP)
      end
    end
  end
end
