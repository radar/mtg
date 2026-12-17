# frozen_string_literal: true

module Magic
  class TriggeredAbility
    # A reflexive triggered ability (603.12): "You may forage. When you do, return target ..." The trigger happens
    # while its parent resolves. It goes on the stack the next time a player would receive priority, so players can
    # respond to it. Its target is announced then, by the targeted choice that performs the effect (603.3d). Create
    # one with `Game#reflexive_trigger!(choice)`.
    class Reflexive < TriggeredAbility
      def initialize(choice:, actor: choice.actor, event: nil)
        super(event:, actor:)
        @choice = choice
      end

      def target_choice = @choice

      # Placement always goes through `target_choice`, so there is nothing to do without a selection.
      def call = nil

      def name = "Reflexive trigger of #{actor.name}"
    end
  end
end
