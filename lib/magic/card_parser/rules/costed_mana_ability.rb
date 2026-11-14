# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A mana ability with a cost beyond a bare "{T}": "{1}, {T}: Add one mana of any color.",
      # "{T}, Sacrifice ~: Add {G}{G}.", "Sacrifice ~: Add {B}{B}.", "{G}: Add {B}.", "{2}, {T}: Add {B} or {G}."
      #
      # The costs are any ActivatedAbility::COST. The mana is a fixed amount ("Add {G}{W}."), a choice of
      # colours ("Add {B} or {G}.", "Add one mana of any color.") or nothing else. Optional tails:
      # "~ deals N damage to you." and "Activate only once each turn.". A bare "{T}:" cost is left to the
      # TapForMana* rules.
      #
      # "~ becomes that color until end of turn." (Foraging Wickermaw) after a choice of colours recolours the source
      # to the colour produced.
      class CostedManaAbility < Data.define(:costs, :mana, :colors, :damage, :once_each_turn, :restriction, :recolor)
        include Rule

        SYMBOL = /\{[WUBRGC]\}/
        COST = ActivatedAbility::COST
        HEAD = /(?<fixed>(?:#{SYMBOL})+)|(?<choice>#{SYMBOL}(?:, #{SYMBOL})*,? or #{SYMBOL})|(?<any>one mana of any color)/
        # "Spend this mana only to cast a creature spell." -> a ManaRestriction class.
        RESTRICTIONS = { "creature" => "CreatureSpells", "instant or sorcery" => "InstantOrSorcerySpell",
                         "instant and sorcery" => "InstantOrSorcerySpell" }.freeze
        # Whole-phrase restrictions: "Spend this mana only to cast a colorless spell or to activate an ability." (Sage of
        # the Unknowable).
        # "...a spell of the chosen type or activate an ability of a source of the chosen type" (Eclipsed Realms) reads the
        # type stored by `Rules::ChooseCreatureType` on this permanent, so its restriction is built with `source:`.
        PHRASE_RESTRICTIONS = { "to cast a colorless spell or to activate an ability" => "ColorlessSpellOrAbility",
                                "to cast a spell of the chosen type or activate an ability of a source of the chosen type" => "ChosenType",
                                "to activate abilities" => "Abilities" }.freeze
        RESTRICTION_ARGS = { "ChosenType" => "source: source" }.freeze
        # "Spend this mana only to cast an Angel spell." (Giada, Font of Hope): a creature type -> `SpellsOfType`.
        SPEND = /(?: Spend this mana only (?:to cast (?:an? )?(?:(?<spend>#{RESTRICTIONS.keys.join('|')})|(?<spend_type>[A-Z][\w-]*)) spells?|(?<phrase>#{PHRASE_RESTRICTIONS.keys.join('|')}))\.)/
        LINE = /\A(?<costs>#{COST}(?:, #{COST})*): Add (?:#{HEAD})\.?(?: ~ deals (?<damage>\d+) damage to you\.?)?#{SPEND}?(?<recolor> ~ becomes that color until end of turn\.)?(?<once> Activate only once each turn\.)?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))
          return if m[:costs] == "{T}" && !m[:spend] && !m[:spend_type] && !m[:phrase] # a bare tap is left to the TapForMana rules
          return if TapForMana.parse(line) || TapForManaChoice.parse(line) # those rules handle their own forms
          return if m[:spend_type] && !Magic::Types::Creatures.values.include?(m[:spend_type])

          restriction = RESTRICTIONS[m[:spend]&.downcase] || PHRASE_RESTRICTIONS[m[:phrase]]
          restriction = "SpellsOfType.new(type: #{m[:spend_type].inspect})" if m[:spend_type]

          mana = ManaCost.parse(m[:fixed]) if m[:fixed]
          colors = if m[:any] then [:all]
                   elsif m[:choice] then m[:choice].scan(SYMBOL).flat_map { ManaCost.parse(_1).keys }
                   end
          return if m[:recolor] && !colors

          new(costs: ActivatedAbility.costs(m[:costs]), mana:, colors:, damage: m[:damage]&.to_i, once_each_turn: !m[:once].nil?,
              restriction:, recolor: !m[:recolor].nil?)
        end

        def initialize(costs:, mana: nil, colors: nil, damage: nil, once_each_turn: false, restriction: nil, recolor: false) = super

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          body = ["costs #{costs.inspect}"]
          body << "once_each_turn" if once_each_turn
          body << (mana ? "def mana_produced = { #{mana.map { |color, amount| "#{color}: #{amount}" }.join(', ')} }" : "choices #{colors.map(&:inspect).join(', ')}")
          if restriction&.include?(".new")
            body << "def mana_restriction = ManaRestriction::#{restriction}"
          elsif restriction
            body << "def mana_restriction = ManaRestriction::#{restriction}.new#{"(#{RESTRICTION_ARGS[restriction]})" if RESTRICTION_ARGS[restriction]}"
          end
          effects = []
          effects << "deal_damage #{damage}, to: source.controller" if damage
          effects << "source.change_colors!([choice])" if recolor
          body << "def resolve!\n  super\n#{effects.map { "  #{_1}" }.join("\n")}\nend" if effects.any?
          "class #{name} < Magic::ManaAbility\n#{body.join("\n").gsub(/^(?=.)/, '  ')}\nend\n"
        end
      end
    end
  end
end
