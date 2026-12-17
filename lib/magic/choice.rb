module Magic
  class Choice
    include BattlefieldFilters
    include EffectShortcuts
    # "If a creature died this turn, ..." inside a target choice (Tragic Banshee).
    include TurnHistory

    attr_reader :actor

    # The event that triggered the ability asking this choice, for effects that read it ("that much damage").
    attr_reader :event

    def initialize(actor:, event: nil)
      @actor = actor
      @event = event
    end

    def trigger_effect(effect, **args)
      actor.trigger_effect(effect, **args)
    end

    def controller = actor.controller
    def game = actor.game

    # The player who makes this choice. Usually the actor's controller; a choice overrides it when someone else decides
    # (the opponent sacrificing to Ruthless Winnower, the caster paying for Mystic Remora).
    def chooser = actor.controller

    module Reassigned
      def chooser = @decision_maker
    end

    def assign_decision_to(player)
      @decision_maker = player
      extend Reassigned
      self
    end

    # Choices over a specific player's vanished cards or objects have
    # no legal answers once that player has left.
    def requires_original_player? = false
    def payment_choice? = respond_to?(:payment_cost)
    def rule_choice? = actor.nil? || actor.is_a?(Player)

    def hand = chooser.hand
    def graveyard = chooser.graveyard
    def library = chooser.library

    # The text a UI shows the player; nil lets the UI fall back to a generic one.
    def prompt = nil

    # For choices resolved with `resolve!(mode:)`: each mode (as passed to resolve!) with its label.
    def modes = {}

    def to_s = inspect
  end
end
