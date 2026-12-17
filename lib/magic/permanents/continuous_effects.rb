module Magic
  module Permanents
    # Rule 613. Start from each object's copiable face, resolve control,
    # then finish each layer across the battlefield before moving on.
    class ContinuousEffects
      extend Forwardable

      def_delegators :@permanent, :card, :copiable_card

      attr_reader :game, :permanent, :controller

      def initialize(game:, permanent:)
        @game = game
        @permanent = permanent
      end

      # A characteristic-setting ability's base power/toughness may depend on the permanent it applies to (Starfield of
      # Nyx: "equal to its mana value"): then `set_base_power(permanent)` takes it as an argument.
      def setting_value(setting, name)
        method = setting.method(name)
        method.arity.zero? ? method.call : method.call(permanent)
      end

      def self.apply_battlefield!(game)
        calculators = game.battlefield.to_a.uniq.map { |p| new(game: game, permanent: p) }
        calculators.first&.apply_layers!(calculators)
      end

      def apply_layers!(all)
        @affected = {}
        all.each do |calc|
          p = calc.permanent
          p.layer_base_stats = nil
          p.lost_all_abilities_by_effect = false
          p.name_override = p.color_override = nil
          p.text_changes = []
          p.types = [*calc.copiable_card.types].uniq
        end
        apply_control!(all)
        abilities = static_abilities
        settings = abilities.of_type(Abilities::Static::CharacteristicSetting).to_a
        run_layer(all, :name_override, settings.select(&:set_name))
        run_layer(all, :text_changes, abilities.of_type(Abilities::Static::TextChange)) { _1.modifiers_by_type(Modifications::TextChange) }
        all.each do |calc|
          p = calc.permanent
          p.types = p.types.map { p.printed_word(_1) }.uniq if p.text_changes.any?
        end
        run_layer(all, :types, shared_type_effects(abilities)) { _1.local_type_effects }
        all.each { |calc| calc.permanent.types = calc.final_types(calc.permanent.types) }
        run_layer(all, :color_override, settings.select(&:set_colors)) { _1.modifiers_by_type(Modifications::Color) }
        all.each do |calc|
          calc.permanent.lost_all_abilities_by_effect = calc.land_type_settings.any?
          calc.permanent.keywords = calc.initial_keywords
          calc.permanent.activated_abilities = calc.initial_activated_abilities
        end
        grants = abilities.select do |effect|
          effect.is_a?(Abilities::Static::KeywordGrant) || effect.is_a?(Abilities::Static::KeywordRemoval) ||
            effect.is_a?(Abilities::Static::GrantActivatedAbilities)
        end.to_a
        run_layer(all, :abilities, grants + settings.select(&:loses_all_abilities?)) { _1.local_keyword_effects }
        creatures = all.select { creature?(_1.permanent.types) }
        creatures.each do |calc|
          card = calc.copiable_card
          calc.permanent.power = (card.base_power if card.respond_to?(:base_power)) || 0
          calc.permanent.toughness = (card.base_toughness if card.respond_to?(:base_toughness)) || 0
        end
        defining, setters = settings.partition(&:characteristic_defining?)
        run_layer(creatures, :base, defining)
        run_layer(creatures, :base, setters) do |calc|
          calc.modifiers_by_type(Modifications::BasePower) + calc.modifiers_by_type(Modifications::BaseToughness)
        end
        creatures.each do |calc|
          p = calc.permanent
          p.layer_base_stats = [p.power, p.toughness]
        end
        run_layer(creatures, :stats, static_abilities.of_type(Abilities::Static::PowerAndToughnessModification)) do |calc|
          calc.modifiers_by_type(Modifications::Power) + calc.modifiers_by_type(Modifications::Toughness) +
            calc.permanent.attachments.to_a + calc.permanent.counters.to_a
        end
        creatures.each do |calc|
          p = calc.permanent
          p.power, p.toughness = p.toughness, p.power if calc.switch_power_and_toughness?
        end
      end

      # A control Aura reads its own controller after effects on the Aura.
      # Probe without invoking controller=, which would remove attackers and
      # reset continuous control even for a purely hypothetical change.
      def apply_control!(all)
        effects = {}
        controllers = {}
        all.each do |calc|
          p = calc.permanent
          chain = p.control_change_effects
          next if chain.empty?

          controllers[p] = chain.first.previous_controller
          chain.each { |effect| effects[effect] = p }
        end
        remaining = effects.keys.sort_by(&:timestamp)
        until remaining.empty?
          dependencies = remaining.to_h do |effect|
            [effect, remaining.select { |other| effect.source == effects[other] && effect != other }]
          end
          effect = independent_effect(remaining, dependencies) { true }
          target = effects.fetch(effect)
          effect.previous_controller = controllers.fetch(target)
          controllers[target] = effect.source ? controllers.fetch(effect.source) { effect.source.controller } : effect.controller
          remaining.delete(effect)
        end
        controllers.each { |p, player| p.controller = player unless p.controller == player }
      end

      # Rule 613.8. Probe each remaining effect against the same partial
      # battlefield. Compare its operation (including affected objects),
      # not the resulting characteristic, then restore before the next probe.
      def run_layer(all, layer, shared)
        # 613.6. A characteristic-setting effect keeps its affected set
        # when it continues into a later layer, even if its source lost it.
        operations = shared.to_h { |effect| [effect, @affected.key?(effect) ? all & @affected[effect] : all] }
        if block_given?
          all.each do |calc|
            yield(calc).each { |effect| (operations[effect] ||= []) << calc }
          end
        end
        effects = operations.keys.sort_by { |effect| effect.respond_to?(:timestamp) ? effect.timestamp : 0 }
        until effects.empty?
          values = effects.to_h { |effect| [effect, changes(effect, operations[effect], layer)] }
          if values.values.all?(&:empty?)
            effects.grep(Abilities::Static::CharacteristicSetting).each { @affected[_1] ||= [] }
            break
          end

          dependencies = effects.to_h { |effect| [effect, []] }
          dynamic = effects.grep(StaticAbility)
          if dynamic.empty?
            effects.each { apply_changes(values.fetch(_1), layer) }
            break
          end
          effects.each do |other|
            next if values[other].empty?
            original = values[other].keys.to_h { |calc| [calc, calc.read_layer(layer)] }
            begin
              apply_changes(values[other], layer)
              dynamic.each do |effect|
                next if effect.equal?(other)
                dependencies[effect] << other if changes(effect, operations[effect], layer) != values[effect]
              end
            ensure
              original.each { |calc, value| calc.write_layer(layer, value) }
            end
          end
          effect = independent_effect(effects, dependencies) { !values[_1].empty? }
          if effect.is_a?(Abilities::Static::CharacteristicSetting)
            @affected[effect] ||= values.fetch(effect).keys
          end
          apply_changes(values.fetch(effect), layer)
          effects.delete(effect)
        end
      end

      def changes(effect, calculators, layer)
        calculators.each_with_object({}) do |calc, changes|
          operation = calc.operation_for(effect, layer, @affected.key?(effect))
          changes[calc] = operation if operation
        end
      end

      def read_layer(layer)
        case layer
        when :base, :stats then [permanent.power, permanent.toughness]
        when :abilities then [permanent.keywords, permanent.activated_abilities, permanent.lost_all_abilities_by_effect]
        else permanent.public_send(layer)
        end
      end

      def write_layer(layer, value)
        case layer
        when :base, :stats then permanent.power, permanent.toughness = value
        when :abilities then permanent.keywords, permanent.activated_abilities, permanent.lost_all_abilities_by_effect = value
        else permanent.public_send("#{layer}=", value)
        end
      end

      def operation_for(effect, layer, continuing)
        if !continuing && effect.is_a?(StaticAbility)
          return if effect.respond_to?(:source) && effect.source.is_a?(Permanent) && effect.source.lost_all_abilities?
          return unless effect.conditions_met? && effect.applies_to?(permanent)
        end
        case layer
        when :types then layer_operation(effect, :types)
        when :text_changes then effect.replacement
        when :name_override then effect.set_name
        when :color_override then effect.is_a?(StaticAbility) ? effect.set_colors : effect.colors
        when :abilities
          return [:grant, [effect.keyword]] if effect.is_a?(Counters::KeywordCounter)
          return [:clear] if effect.is_a?(Abilities::Static::CharacteristicSetting)
          return [:activate, [effect.ability_class]] if effect.is_a?(Modifications::GrantActivatedAbility)
          return [:activate, effect.granted_abilities] if effect.is_a?(Abilities::Static::GrantActivatedAbilities)
          layer_operation(effect, :keywords)
        when :base
          case effect
          when Modifications::BasePower then [effect.base_power, nil]
          when Modifications::BaseToughness then [nil, effect.base_toughness]
          else
            values = [setting_value(effect, :set_base_power), setting_value(effect, :set_base_toughness)]
            values if values.any?
          end
        when :stats
          [effect.respond_to?(:power_modification) ? effect.power_modification : 0,
           effect.respond_to?(:toughness_modification) ? effect.toughness_modification : 0]
        end
      end

      def apply_changes(changes, layer)
        changes.each do |calc, op|
          current = calc.read_layer(layer)
          value = case layer
          when :abilities
            keywords, activated, lost = current
            case op.first
            when :clear then [[], [], true]
            when :activate then [keywords, activated + op.last.map { _1.new(source: calc.permanent) }, lost]
            else [apply_operation(keywords, op), activated, lost]
            end
          when :text_changes then current + [op]
          when :types then apply_operation(current, op)
          when :base then [op.first || current.first, op.last || current.last]
          when :stats then [current.first + op.first, current.last + op.last]
          else op
          end
          calc.write_layer(layer, value)
        end
      end

      def apply!
        if game.battlefield.include?(permanent)
          self.class.apply_battlefield!(game)
        else
          apply_layers!([self])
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

      def switch_power_and_toughness?
        # Multiple switches commute -- only parity matters.
        modifiers_by_type(Modifications::SwitchPowerToughness).count.odd?
      end

      def modifiers_by_type(type)
        permanent.modifiers.select { |modifier| modifier.is_a?(type) }
      end

      def shared_type_effects(abilities)
        abilities.select do |ability|
          ability.is_a?(Abilities::Static::TypeGrant) || ability.is_a?(Abilities::Static::TypeRemoval) ||
            ability.is_a?(Abilities::Static::LandTypeSetting) ||
            (ability.is_a?(Abilities::Static::CharacteristicSetting) && ability.set_types)
        end.to_a
      end

      def local_type_effects
        effects = permanent.attachments.select { _1.type_grants.any? }
        [Modifications::AdditionalType, Modifications::RemoveTypes, Modifications::LoseCreatureTypes,
         Modifications::SetCreatureTypes].each { |kind| effects.concat(modifiers_by_type(kind)) }

        effects
      end

      def final_types(types)
        # Reconfigure (702.151): "While attached, this isn't a creature."
        types -= [T::Creature] if permanent.attached_to && copiable_card.respond_to?(:reconfigure?) && copiable_card.reconfigure?
        # Impending: "isn't a creature until the last is removed."
        types -= [T::Creature] if permanent.impending_now?
        # Bestow: while attached it is an Aura enchantment, with none of its creature types.
        types = [T::Enchantment, "Aura"] if permanent.bestowed_now?
        types
      end

      def layer_operation(effect, layer)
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
      def independent_effect(effects, dependencies)
        effects.each do |via|
          dependencies.each_value { |deps| deps.replace(deps | dependencies[via]) if deps.include?(via) }
        end
        effects.find { |effect| yield(effect) && dependencies[effect].all? { |other| dependencies[other].include?(effect) } }
      end

      protected :local_type_effects, :final_types, :layer_operation

      def land_type_settings
        static_abilities_for(permanent).of_type(Abilities::Static::LandTypeSetting)
      end

      def initial_keywords
        permanent.lost_all_abilities? ? [] : [*copiable_card.keywords]
      end

      def local_keyword_effects
        effects = modifiers_by_type(Modifications::GrantActivatedAbility) + modifiers_by_type(Modifications::KeywordGrant) +
          modifiers_by_type(Modifications::KeywordRemoval) + permanent.attachments.select { _1.keyword_grants.any? } +
          permanent.counters.grep(Counters::KeywordCounter)
        effects.select { _1.timestamp > permanent.ability_loss_timestamp }
      end

      def static_abilities_for(permanent)
        static_abilities.applies_to(permanent)
      end

      def initial_activated_abilities
        class_types = permanent.lost_all_abilities? ? [] : permanent.types.select { |type| type.is_a?(Class) }
        [
          *(permanent.lost_all_abilities? ? [] : copiable_card.activated_abilities),
          # Land types specifically give one mana ability each
          *class_types.flat_map { |type| type::ManaAbility},
          *land_type_setting_mana_ability,
        ]
        .map do |ability|
          ability.new(source: permanent)
        end
      end

      # The land type set by a LandTypeSetting brings its mana ability even though the land lost its own abilities.
      protected :modifiers_by_type, :land_type_settings, :initial_keywords,
                :local_keyword_effects, :initial_activated_abilities, :switch_power_and_toughness?

      def land_type_setting_mana_ability
        setting = land_type_settings.max_by(&:timestamp)
        setting ? [setting.land_type::ManaAbility] : []
      end

    end
  end
end
