module Magic
  class Stack
    # A copy of a spell or ability on the stack (rule 707.10). It sits above the original, can be responded to or
    # countered, and resolves by reproducing the original's effect with its own targets. It is not a card: it never
    # changes zone and ceases to exist when it leaves the stack.
    #
    # `receiver` is whatever `CopyEffect.resolve!` accepts: a spell card, an ability, or a stand-in object.
    class SpellCopy
      include Actions::ResolutionTargets

      attr_reader :receiver, :targets, :controller

      def initialize(receiver:, targets:, controller:, copied_spell: nil)
        @copied_spell = copied_spell
        @receiver = receiver
        @controller = controller
        @modes = []
        @options = {}
        if spell?
          original = game.stack.spells.find { _1.card.equal?(receiver) }
          @receiver = receiver.spell_copy_for(controller)
          @options = original&.copy_options || {}
          @modes = Array(original&.modes).map { _1.copy_for(@receiver, controller, _1.targets) }
        else
          original = game.stack.abilities.find { _1.respond_to?(:ability) && _1.ability.equal?(receiver) }
          @options[:distribution] = original.copy_distribution if original.respond_to?(:copy_distribution)
        end
        if @modes.any?
          @targets = @modes.flat_map(&:targets)
        elsif original.respond_to?(:copy_target_slots)
          copy_target_slots(original, targets)
        else
          remember_targets(targets)
        end
      end

      def put_on_stack!
        game.stack.add(self)
        CopyEffect.notify_copied!(game, spell: @copied_spell, player: controller) if @copied_spell
        source = receiver.is_a?(Ability) ? receiver.source : receiver
        targets.grep(Permanent).uniq.each do |target|
          game.notify!(Events::BecameTarget.new(permanent: target, controller: controller, source: source))
        end
      end

      # Each mode has its own occurrences of "target" and restrictions.
      def target_groups
        modes.empty? ? [[receiver, targets]] : modes.map { [_1.mode, _1.targets] }
      end

      include TargetSelection

      def target_source = receiver.is_a?(Ability) ? receiver.source : receiver

      def retarget!(selected)
        validate_targets!(selected)
        offset = 0
        @modes = modes.map do |mode|
          slots = selected.slice(offset, mode.targets.size)
          offset += slots.size
          mode.copy_for(receiver, controller, slots)
        end
        copy_target_slots(self, selected)
      end

      attr_reader :modes
      def copy_options = @options.dup
      def spell? = receiver.is_a?(Card)
      def card = receiver
      def player = controller

      def name
        "Copy of #{receiver.respond_to?(:name) ? receiver.name : receiver.class.name}"
      end

      def game
        controller.game
      end

      def resolve!
        if modes.any?
          remaining = modes.map(&:resolution_targets)
          return if targets.any? && remaining.none?(&:any?)

          modes.zip(remaining).each { |mode, legal| mode.resolve!(legal) }
          return
        end
        legal = legal_targets_at_resolution(receiver) do |target, index|
          if receiver.respond_to?(:target_choices)
            pools = receiver.method(:target_choices).arity == 1 ? receiver.target_choices(controller) : receiver.target_choices
            next false unless (index ? pools[index] : pools)&.include?(target)
          end
          source = receiver.is_a?(Ability) ? receiver.source : receiver
          Targetable.targetable_by?(target, source: source, controller: controller, spell: !receiver.is_a?(Ability))
        end
        return if targets.any? && legal.none?

        options = @options.merge(controller: controller)
        if (division = options[:distribution])
          options[:distribution] = targets.zip(division).to_h.slice(*legal)
        end
        Magic::CopyEffect.resolve!(receiver, targets: legal, **options)
      end

      # Already removed from the stack by `Stack#counter!`; a copy has nowhere to go.
      def countered!
      end

      def exile!
      end
    end
  end
end
