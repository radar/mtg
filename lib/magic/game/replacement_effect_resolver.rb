module Magic
  class Game
    class ReplacementEffectResolver
      # 903.9b. Check the destination again after any other replacement.
      # The owner may decline for this destination and choose again if it changes.
      class CommanderReturn < ReplacementEffect
        def call(move)
          card = move.target
          return move unless card.owner.return_commander?(card, move.to)

          Effects::MoveCardZone.new(source: move.source, target: card, from: move.from, to: card.game.command_zone)
        end
      end

      def initialize(game:)
        @game = game
      end

      def resolve(effect, applied_replacement_keys: [])
        current_effect = effect
        applied_replacement_keys = applied_replacement_keys.dup

        loop do
          context = ReplacementEffectContext.new(
            effect: current_effect,
            applied_replacement_keys: applied_replacement_keys,
          )

          replacement_effects = applicable_replacement_effects(
            context: context,
          )
          log_candidates(context: context, replacement_effects: replacement_effects)
          break if replacement_effects.empty?

          replacement_effect = game.choose_replacement_effect(
            effect: context.effect,
            replacement_context: context,
            replacement_effects: replacement_effects,
          )
          log_selected_replacement(context: context, replacement_effect: replacement_effect)
          break unless replacement_effect

          new_effect = replacement_effect.call_with_context(context)
          log_application(
            original_effect: current_effect,
            replacement_effect: replacement_effect,
            new_effect: new_effect,
          )

          applied_replacement_keys << replacement_key_for(replacement_effect)
          current_effect = new_effect

          # Each event a replacement split the original into is still subject to the
          # replacement effects that haven't been applied yet.
          if current_effect.is_a?(Effects::Multiple)
            return Effects::Multiple.new(
              source: current_effect.source,
              effects: current_effect.effects.map { resolve(_1, applied_replacement_keys: applied_replacement_keys) },
            )
          end
        end

        current_effect
      end

      private

      attr_reader :game

      def logger
        game.logger
      end

      def applicable_replacement_effects(context:)
        candidates = game.replacement_effect_sources.flat_map do |source|
          if source.respond_to?(:replacement_effects_for)
            source.replacement_effects_for(context)
          elsif source.respond_to?(:replacement_effect_for)
            Array(source.replacement_effect_for(context))
          else
            []
          end
        end
        move = context.effect
        if game.commander? && move.is_a?(Effects::MoveCardZone) && (move.to.hand? || move.to.library?) &&
            move.target.owner.commander_card?(move.target)
          replacement = CommanderReturn.new(receiver: move)
          candidates << replacement unless context.applied_replacement_keys.include?(replacement_key_for(replacement))
        end
        groups = candidates.group_by(&:category)
        category = ReplacementEffect::CATEGORIES.find { groups.key?(_1) }
        groups.fetch(category, [])
      end

      def replacement_key_for(replacement_effect)
        [replacement_effect.receiver.object_id, replacement_effect.class]
      end

      def replacement_effect_identifier(replacement_effect)
        "#{replacement_effect.class}(receiver=#{replacement_effect.receiver})"
      end

      def log_candidates(context:, replacement_effects:)
        payload = {
          effect: context.effect.class.name,
          affected_controller: context.affected_controller,
          candidates: replacement_effects.map { replacement_effect_identifier(_1) },
        }
        logger.debug "REPLACEMENT_CANDIDATES: #{payload.inspect}"
      end

      def log_selected_replacement(context:, replacement_effect:)
        payload = {
          effect: context.effect.class.name,
          selected: replacement_effect && replacement_effect_identifier(replacement_effect),
        }
        logger.debug "REPLACEMENT_SELECTED: #{payload.inspect}"
      end

      def log_application(original_effect:, replacement_effect:, new_effect:)
        payload = {
          original: original_effect.class.name,
          replacement: replacement_effect_identifier(replacement_effect),
          result: new_effect.class.name,
        }
        logger.debug "REPLACEMENT_APPLIED: #{payload.inspect}"
      end
    end
  end
end
