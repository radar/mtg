module Magic
  module Permanents
    module Enchantment
      extend Forwardable
      def_delegators :@card, :can_activate_ability?, :does_not_untap_during_untap_step?

      attr_reader :attached_to

      def attach_to!(target)
        detach!
        target.attachments << self
        @attached_to = target
        target.gain_control_while_attached!(self) if card.respond_to?(:grants_control_of_enchanted?) && card.grants_control_of_enchanted? &&target.respond_to?(:gain_control_while_attached!)
      end

      def detach!
        previous = attached_to
        attached_to&.attachments&.delete(self)
        @attached_to = nil
        previous.attachment_removed!(self) if previous.respond_to?(:attachment_removed!)
      end

      def power_modification
        power_and_toughness_modifications.sum(&:power_modification)
      end

      private

      def power_and_toughness_modifications
        static_abilities.select { |ability| ability.is_a?(Abilities::Static::PowerAndToughnessModification) }
      end
    end
  end
end
