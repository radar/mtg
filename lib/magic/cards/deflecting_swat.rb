module Magic
  module Cards
    DeflectingSwat = Instant("Deflecting Swat") do
      cost generic: 2, red: 1
    end

    class DeflectingSwat < Instant
      def single_target?
        true
      end

      def free_with_commander? = true

      # A spell or ability with no targets is still a legal target for Swat.
      def target_choices
        game.stack.spells + game.stack.abilities
      end

      def resolve!(target:)
        return if RetargetChoice.new(actor: self, target_item: target).targets.empty?

        game.choices.add(MayRetargetChoice.new(actor: self, target_item: target))
      end

      class RetargetChoice < Magic::Choice
        include Magic::Stack::TargetSelection

        def initialize(actor:, target_item:)
          super(actor: actor)
          @item = target_item
        end

        # The Swat player chooses, but hexproof and protection refer to the
        # controller and source of the original spell or ability.
        def chooser = actor.controller
        def controller = @item.respond_to?(:player) ? @item.player : @item.controller
        def spell? = game.stack.spells.include?(@item)

        def target_source
          return @item.target_source if @item.is_a?(Magic::Stack::SpellCopy)
          return @item.card if spell?
          return @item.actor if @item.is_a?(TriggeredAbility)

          @item.ability.source
        end

        def groups
          return [] unless @item.respond_to?(:targets)
          return @item.modes if @item.respond_to?(:modes) && @item.modes.any?

          [@item]
        end

        def target_groups
          return @item.target_groups if @item.is_a?(Magic::Stack::SpellCopy)

          groups.map do |group|
            object = case group
            when TriggeredAbility then group.selection
            when Actions::Cast::Mode then group.mode
            when Actions::Cast then group.card
            else group.ability
            end
            [object, group.targets]
          end
        end

        def targets = target_groups.flat_map(&:last)
        def choice_amount = targets.size
        def choices = choices_for(0)

        def resolve!(target: nil, index: 0, targets: nil)
          original = self.targets
          unless targets
            raise ArgumentError, "Unknown target slot" unless index.is_a?(Integer) && index.between?(0, original.size - 1)
            targets = original.dup
            targets[index] = target
          end
          if @item.is_a?(Magic::Stack::SpellCopy)
            @item.retarget!(targets)
          else
            validate_targets!(targets)
            offset = 0
            groups.each do |group|
              group.copy_target_slots(group, targets.slice(offset, group.targets.size))
              offset += group.targets.size
            end
          end
          (targets - original).grep(Permanent).uniq.each do |permanent|
            game.notify!(Events::BecameTarget.new(permanent:, controller:, source: target_source))
          end
        end
      end

      class MayRetargetChoice < Magic::Choice::May
        def initialize(actor:, target_item:)
          super(actor: actor)
          @target_item = target_item
        end

        def resolve!
          game.choices.add(RetargetChoice.new(actor: actor, target_item: @target_item))
        end
      end
    end
  end
end
