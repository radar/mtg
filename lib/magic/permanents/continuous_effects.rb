module Magic
  module Permanents
    # Applies rule 613's layers, in order, recomputing every characteristic from
    # scratch each time (called after any mutation that could change one: entering
    # the battlefield, gaining/losing a modifier, cleanup, ...). Layers 1 and 2 are
    # resolved elsewhere (Permanent#copiable_card/#copied_card and
    # Permanent#controller=/#gain_control_until_eot! respectively -- both already
    # apply eagerly rather than being recomputed here) and are only labelled below
    # so the pipeline documents all seven layers rather than silently skipping two.
    #
    # Type and keyword effects use dependency order within layers 4 and 6.
    class ContinuousEffects
      extend Forwardable

      def_delegators :@permanent, :card, :copiable_card

      attr_reader :game, :permanent, :controller

      def initialize(game:, permanent:)
        @game = game
        @permanent = permanent
      end

      # 613.7, layer 7b: the resolved base power/toughness (before 7c modifiers,
      # counters and attachments) -- exposed publicly so Permanent#base_power/
      # #base_toughness (e.g. Zinnia, Valley's Voice's "base power 1" count) share
      # the same timestamp-ordered resolution as #calculate_power/#calculate_toughness,
      # rather than a second, characteristic-setting-blind implementation.
      def base_power
        last_by_timestamp(
          modifiers_by_type(Modifications::BasePower).map { [_1.timestamp, _1.base_power] } +
          characteristic_settings.filter_map { |setting| (value = setting_value(setting, :set_base_power)) && [setting.timestamp, value] },
        ) || (copiable_card.base_power if copiable_card.respond_to?(:base_power)) || 0
      end

      def base_toughness
        last_by_timestamp(
          modifiers_by_type(Modifications::BaseToughness).map { [_1.timestamp, _1.base_toughness] } +
          characteristic_settings.filter_map { |setting| (value = setting_value(setting, :set_base_toughness)) && [setting.timestamp, value] },
        ) || (copiable_card.base_toughness if copiable_card.respond_to?(:base_toughness)) || 0
      end

      # A characteristic-setting ability's base power/toughness may depend on the permanent it applies to (Starfield of
      # Nyx: "equal to its mana value"): then `set_base_power(permanent)` takes it as an argument.
      def setting_value(setting, name)
        method = setting.method(name)
        method.arity.zero? ? method.call : method.call(permanent)
      end

      def apply!
        game.logger.debug "Applying continuous effects for #{permanent}"

        # Layer 1 (copy): Permanent#copiable_card already resolves copy effects
        # for every characteristic below.
        # Layer 2 (control): applied eagerly by Permanent#gain_control_until_eot!/
        # #controller=, not recomputed here.

        # Layer 3 (text-changing, e.g. "loses all abilities")
        permanent.lost_all_abilities_by_effect = characteristic_settings.any?(&:loses_all_abilities?) || land_type_settings.any?

        # Layer 4 (type-changing)
        types = calculate_types
        permanent.types = types
        game.logger.debug "Types: #{types}"

        # Layer 5 (colour-changing)
        permanent.color_override = calculate_color
        permanent.name_override = characteristic_settings.select(&:set_name).max_by(&:timestamp)&.set_name

        # Layer 6 (ability add/remove)
        permanent.activated_abilities = calculate_activated_abililities
        permanent.keywords = calculate_keywords
        game.logger.debug "Keywords: #{permanent.keywords}"

        # Layer 7: power/toughness (7a characteristic-defining, 7b set, 7c modify
        # incl. counters, 7d switch)
        if creature?(types)
          power = calculate_power
          toughness = calculate_toughness
          power, toughness = toughness, power if switch_power_and_toughness?
          permanent.power = power
          game.logger.debug "Power: #{permanent.power}"
          permanent.toughness = toughness
          game.logger.debug "Toughness: #{permanent.toughness}"
        end
      end

      private

      def static_abilities
        StaticAbilities.new(game.battlefield.static_abilities.to_a + graveyard_static_abilities + emblem_static_abilities)
      end

      def emblem_static_abilities
        game.emblems.flat_map { |emblem| emblem.static_abilities.map { |ability| ability.new(source: emblem) } }
      end

      def graveyard_static_abilities
        game.players.flat_map do |player|
          player.graveyard.cards.flat_map do |card|
            card.graveyard_static_abilities.map { |ability| ability.new(source: card) }
          end
        end
      end

      def creature?(types)
        types.include?(T::Creature)
      end

      # 613.7: among effects competing to set the same layer-7b value, the one
      # with the latest timestamp wins. `entries` is a list of `(timestamp, value)`
      # pairs; nil values (no setter present) are already filtered by the callers.
      def last_by_timestamp(entries)
        entries.max_by(&:first)&.last
      end

      def calculate_power
        [
          permanent.counters,
          modifiers_by_type(Modifications::Power),
          power_toughness_static_abilities,
          permanent.attachments,
        ]
          .flatten
          .sum(base_power) do |modification|
            # A counter with no rules of its own (blessing, poison, page...) adds nothing, even to a creature.
            modification.respond_to?(:power_modification) ? modification.power_modification : 0
          end
      end

      def calculate_toughness
        [
          permanent.counters,
          modifiers_by_type(Modifications::Toughness),
          power_toughness_static_abilities,
          permanent.attachments,
        ]
          .flatten
          .sum(base_toughness) do |modification|
            modification.respond_to?(:toughness_modification) ? modification.toughness_modification : 0
          end
      end

      def switch_power_and_toughness?
        # Multiple switches commute -- only parity matters.
        modifiers_by_type(Modifications::SwitchPowerToughness).count.odd?
      end

      def modifiers_by_type(type)
        permanent.modifiers.select { |modifier| modifier.is_a?(type) }
      end

      def calculate_types
        types = [*copiable_card.types].uniq
        effects = static_abilities.select do |ability|
          ability.is_a?(Abilities::Static::TypeGrant) || ability.is_a?(Abilities::Static::TypeRemoval) ||
            ability.is_a?(Abilities::Static::LandTypeSetting) ||
            (ability.is_a?(Abilities::Static::CharacteristicSetting) && ability.set_types)
        end.to_a
        effects.concat(permanent.attachments.select { _1.type_grants.any? })
        [Modifications::AdditionalType, Modifications::RemoveTypes, Modifications::LoseCreatureTypes,
         Modifications::SetCreatureTypes].each { |kind| effects.concat(modifiers_by_type(kind)) }

        types = ordered_layer(types, effects, :types)
        # Reconfigure (702.151): "While attached, this isn't a creature."
        types -= [T::Creature] if permanent.attached_to && copiable_card.respond_to?(:reconfigure?) && copiable_card.reconfigure?
        # Impending: "isn't a creature until the last is removed."
        types -= [T::Creature] if permanent.impending_now?
        # Bestow: while attached it is an Aura enchantment, with none of its creature types.
        types = [T::Enchantment, "Aura"] if permanent.bestowed_now?
        types
      end

      # Evaluate against the current partial layer, never the result of a previous tick.
      def ordered_layer(values, effects, layer)
        effects.sort_by!(&:timestamp)
        until effects.empty?
          operations = effects.to_h { |effect| [effect, layer_operation(effect, values, layer)] }
          break unless operations.values.any?

          effect = next_effect(effects, operations, values, layer)
          values = apply_operation(values, operations.fetch(effect))
          effects.delete(effect)
        end
        values
      end

      def layer_operation(effect, values, layer)
        saved = permanent.public_send(layer)
        permanent.public_send("#{layer}=", values)
        if effect.is_a?(StaticAbility)
          return unless effect.conditions_met? && effect.applies_to?(permanent)
        end
        if layer == :keywords
          return case effect
          when Abilities::Static::KeywordRemoval then [:lose, effect.keyword_removals]
          when Abilities::Static::KeywordGrant then [:grant, effect.keyword_grants_for(permanent)]
          when Modifications::KeywordRemoval then [:lose, [effect.keyword_removal]]
          when Modifications::KeywordGrant then [:grant, [effect.keyword_grant]]
          else [:grant, effect.keyword_grants]
          end
        end
        case effect
        when Abilities::Static::CharacteristicSetting then [:set, effect.set_types]
        when Abilities::Static::LandTypeSetting then [:land, effect.land_type]
        when Abilities::Static::TypeRemoval then [:remove, effect.type_removal]
        when Modifications::RemoveTypes then [:remove, effect.removed_types]
        when Modifications::LoseCreatureTypes then [:remove, Magic::Types::Creatures.values]
        when Modifications::SetCreatureTypes then [:subtypes, effect.type_grants]
        else [:add, effect.type_grants]
        end
      ensure
        permanent.public_send("#{layer}=", saved)
      end

      def apply_operation(types, operation)
        kind, value = operation
        case kind
        when :grant then types + value
        when :lose
          types.reject { |keyword| value.any? { |gone| keyword == gone || (gone.is_a?(Class) && keyword.is_a?(gone)) } }
        when :set then value
        when :add then types | value
        when :remove then types - value
        when :subtypes then (types - Magic::Types::Creatures.values) | value
        when :land
          types.reject { |type| type.is_a?(Class) && type < Magic::Types::Lands::BasicLand || Magic::Types::Lands::OTHER_SUBTYPES.include?(type) } | [value]
        else types
        end
      end

      # 613.8: re-evaluate after every application. Ignore edges inside
      # dependency loops, preserving dependencies on effects outside the loop.
      def next_effect(effects, operations, types, layer)
        return effects.first if effects.one?

        dependencies = effects.to_h do |effect|
          [effect, effects.select do |other|
            next false if effect == other || !operations[other]

            after = apply_operation(types, operations[other])
            after != types && layer_operation(effect, after, layer) != operations[effect]
          end]
        end
        effects.each do |via|
          dependencies.each_value { |deps| deps.replace(deps | dependencies[via]) if deps.include?(via) }
        end
        effects.find { |effect| operations[effect] && dependencies[effect].all? { |other| dependencies[other].include?(effect) } }
      end

      def land_type_settings
        static_abilities_for(permanent).of_type(Abilities::Static::LandTypeSetting)
      end

      def calculate_color
        last_by_timestamp(
          modifiers_by_type(Modifications::Color).map { [_1.timestamp, _1.colors] } +
          characteristic_settings.select(&:set_colors).map { [_1.timestamp, _1.set_colors] },
        )
      end

      def calculate_keywords
        keywords = permanent.lost_all_abilities? ? [] : [*copiable_card.keywords]
        if survives_losing_abilities?(0)
          keywords.concat(permanent.counters.filter_map { _1.keyword if _1.respond_to?(:keyword) })
        end
        effects = static_abilities.select do |ability|
          ability.is_a?(Abilities::Static::KeywordGrant) || ability.is_a?(Abilities::Static::KeywordRemoval)
        end.to_a
        effects.concat(modifiers_by_type(Modifications::KeywordGrant))
        effects.concat(modifiers_by_type(Modifications::KeywordRemoval))
        effects.concat(permanent.attachments.select { _1.keyword_grants.any? })
        effects.select! { survives_losing_abilities?(_1.timestamp) }
        ordered_layer(keywords, effects, :keywords)
      end

      # 613.1f and 613.7: "loses all abilities" (layer 6) removes the abilities other effects have granted *before* it,
      # in timestamp order. An ability granted after it (Humility, then an Equipment that gives flying) is kept. Without
      # such an effect, everything granted is kept.
      def survives_losing_abilities?(granted_at)
        latest_loss = characteristic_settings.select(&:loses_all_abilities?).map(&:timestamp).max
        latest_loss.nil? || granted_at > latest_loss
      end

      def characteristic_settings
        static_abilities_for(permanent).of_type(Abilities::Static::CharacteristicSetting)
      end

      def power_toughness_static_abilities
        static_abilities_for(permanent).of_type(Abilities::Static::PowerAndToughnessModification)
      end

      def static_abilities_for(permanent)
        static_abilities.applies_to(permanent)
      end

      def calculate_activated_abililities
        class_types = permanent.lost_all_abilities? ? [] : permanent.types.select { |type| type.is_a?(Class) }
        [
          *(permanent.lost_all_abilities? ? [] : copiable_card.activated_abilities),
          # Land types specifically give one mana ability each
          *class_types.flat_map { |type| type::ManaAbility},
          *land_type_setting_mana_ability,
          *granted_activated_abilities,
          *modifiers_by_type(Modifications::GrantActivatedAbility).map(&:ability_class),
        ]
        .map do |ability|
          ability.new(source: permanent)
        end
      end

      # The land type set by a LandTypeSetting brings its mana ability even though the land lost its own abilities.
      def land_type_setting_mana_ability
        setting = land_type_settings.max_by(&:timestamp)
        setting ? [setting.land_type::ManaAbility] : []
      end

      def granted_activated_abilities
        static_abilities_for(permanent)
          .of_type(Abilities::Static::GrantActivatedAbilities)
          .select { survives_losing_abilities?(_1.timestamp) }
          .flat_map(&:granted_abilities)
      end
    end
  end
end
