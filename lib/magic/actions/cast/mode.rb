module Magic
  module Actions
    class Cast < Action
      class Mode
        include Magic::ResolvesWithArgs
        include ResolutionTargets

        attr_reader :mode, :targets

        def initialize(mode, source: nil, controller: nil)
          @mode = mode
          @source = source
          @controller = controller
          @targets = []
        end

        def copy_for(card, controller, selected)
          instance = mode.class.new(game: card.game, card: card)
          instance.x_value = mode.x_value
          self.class.new(instance, source: card, controller: controller).tap do |copy|
            copy.copy_target_slots(self, selected)
          end
        end

        def target_choices
          choices = mode.method(:target_choices)
          choices = choices.arity == 1 ? mode.target_choices(@controller) : mode.target_choices
        end

        def can_target?(target, index = nil)
          choices = index ? target_choices[index] : target_choices
          choices && choices.include?(target) && Targetable.targetable_by?(target, source: @source, controller: @controller, spell: true)
        end

        def targeting(*targets)
          if mode.respond_to?(:multi_target?) && mode.multi_target?
            return multi_target(*targets)
          end

          # "Exile up to X target cards": a mode answering `max_targets` rejects more targets than that.
          if mode.respond_to?(:max_targets) && targets.size > mode.max_targets
            raise InvalidTarget, "#{mode.class} takes at most #{mode.max_targets} targets"
          end

          targets.each do |target|
            raise InvalidTarget, "Invalid target for #{mode.class}: #{target}" unless can_target?(target)
          end
          remember_targets(targets)
          self
        end

        # Mirrors Actions::Cast#multi_target: a mode with its own multi_target? (one
        # target list per index, "N damage to any target and M damage to any other
        # target"-style) never had this -- #targeting called it unconditionally but
        # nothing defined it, so a multi-target mode always raised NoMethodError.
        def multi_target(*targets)
          targets.each_with_index do |target, index|
            raise InvalidTarget, "Invalid target for #{mode.class}: #{target}" unless can_target?(target, index)
          end
          if mode.respond_to?(:distinct_targets?) && mode.distinct_targets? && targets.uniq.size != targets.size
            raise InvalidTarget, "#{mode.class} needs different targets"
          end
          if mode.respond_to?(:targets_legal?) && !mode.targets_legal?(targets)
            raise InvalidTarget, "Invalid targets for #{mode.class}: #{targets.map(&:name).join(', ')}"
          end

          remember_targets(targets)
          self
        end

        def resolution_targets
          legal_targets_at_resolution(mode) { |target, index| can_target?(target, index) }
        end

        def resolve!(legal = resolution_targets)
          return if targets.any? && legal.none?

          resolve_with_args(mode, target: legal.first, targets: legal)
        end

      end
    end
  end
end
