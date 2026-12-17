module Magic
  module Permanents
    module Modifications
      def add_types(*types, until_eot: true)
        modifiers << AdditionalType.new(
          types: types,
          until_eot:,
        )
      end

      # "The token isn't legendary": the permanent stops being of these types.
      def remove_types(*types, until_eot: true)
        modifiers << RemoveTypes.new(types: types, until_eot:)
      end

      # "It has '{2}, {T}, Sacrifice this artifact: ...'": adds an activated ability class to this permanent.
      def grant_activated_ability!(ability_class, until_eot: false)
        modifiers << GrantActivatedAbility.new(ability_class:, until_eot:)
        apply_continuous_effects!
      end

      # "~ becomes a Werewolf.": replaces its creature types (see Modifications::SetCreatureTypes).
      def become_creature_type!(*types, until_eot: false)
        modifiers << SetCreatureTypes.new(types: types, until_eot:)
        apply_continuous_effects!
      end

      # "~ becomes a 4/4 artifact creature until end of turn." (a manland, Firdoch Core)
      def become_creature!(power:, toughness:, types: [], until_eot: true)
        modifiers << AdditionalType.new(types: [T::Creature, *types], until_eot:)
        modifiers << BasePower.new(base_power: power, until_eot:)
        modifiers << BaseToughness.new(base_toughness: toughness, until_eot:)
        apply_continuous_effects!
      end

      def modify_base_power(power, until_eot: true)
        modifiers << BasePower.new(
          base_power: power,
          until_eot:,
        )
      end

      def modify_power(power, until_eot: true)
        modifiers << Power.new(
          power_modification: power,
          until_eot:,
        )
      end

      def modify_base_toughness(toughness, until_eot: true)
        modifiers << BaseToughness.new(
          base_toughness: toughness,
          until_eot:,
        )
      end

      def modify_toughness(toughness, until_eot: true)
        modifiers << Toughness.new(
          toughness_modification: toughness,
          until_eot:,
        )
      end

      # "~'s power and toughness are switched until end of turn."
      def switch_power_and_toughness!(until_eot: true)
        modifiers << SwitchPowerToughness.new(until_eot: until_eot)
      end

      # "~ becomes red until end of turn" / "becomes all colors": replaces its colors.
      def change_colors!(colors, until_eot: true)
        modifiers << Color.new(colors: colors, until_eot: until_eot)
      end

      def change_text!(from:, to:, until_eot: true)
        modifiers << TextChange.new(from:, to:, until_eot:)
      end

      def grant_keyword(keyword, until_eot: true)
        modifiers << KeywordGrant.new(keyword_grant: keyword, until_eot: until_eot)
      end

      def lose_keyword!(keyword, until_eot: true)
        modifiers << KeywordRemoval.new(keyword_removal: keyword, until_eot: until_eot)
        apply_continuous_effects!
      end

      def lose_creature_types!(until_eot: true)
        modifiers << LoseCreatureTypes.new(until_eot:)
        apply_continuous_effects!
      end

      def lost_creature_types?
        modifiers.any? { |modifier| modifier.is_a?(LoseCreatureTypes) }
      end

      def prevent_blocking!(until_eot: true)
        modifiers << CannotBlock.new(until_eot: until_eot)
      end

      def prevented_from_blocking?
        modifiers.any? { |modifier| modifier.is_a?(CannotBlock) }
      end

      def method_missing(method_name, **kwargs)
        match = method_name.to_s.match(/\Agrant_(\w+)!\z/)
        if match && Cards::Keywords.const_defined?(match[1].upcase)
          grant_keyword(Cards::Keywords.const_get(match[1].upcase), **kwargs)
        else
          super
        end
      end

      def respond_to_missing?(method_name, include_private = false)
        match = method_name.to_s.match(/\Agrant_(\w+)!\z/)
        (match && Cards::Keywords.const_defined?(match[1].upcase)) || super
      end
    end
  end
end
