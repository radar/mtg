# frozen_string_literal: true

module Magic
  # Decisions for a Player. Override the defaults for pregame decisions,
  # replacement ordering and the division of a blocker's combat damage.
  class Agent
    def choose_mana_units(game, color, count, units, use) = units.take(count)
    def choose_replacement_effect(game, context, candidates) = candidates.first
    def assign_blocker_damage(game, blocker, attackers) = nil
    def choose_starting_player(game, chooser) = chooser
    def reverse_attack_mana?(game) = true
    def return_commander?(game, card, destination) = true
    def mulligan?(game, player, count) = false
    def bottom_cards(game, player, count) = player.hand.cards.last(count)

    # Choose which action to take from the actions currently available.
    # `legal_actions` is whatever `Game#legal_actions(player)` (C2b) would
    # enumerate: castable spells, playable lands, activatable abilities,
    # attack/block declarations, or `nil`/pass.
    def choose_action(game, legal_actions)
      raise NotImplementedError, "#{self.class} must implement #choose_action"
    end

    # Choose `count` targets from `targets` (already filtered to legal ones).
    def choose_targets(game, targets, count: 1)
      raise NotImplementedError, "#{self.class} must implement #choose_targets"
    end

    # Choose how to assign blockers to attackers. `attackers` is the list of
    # attacking permanents this agent's creatures may block. Returns a
    # mapping of `blocker => attacker`.
    def choose_blockers(game, attackers)
      raise NotImplementedError, "#{self.class} must implement #choose_blockers"
    end

    # Choose how to pay a mana cost from the mana currently available.
    # Returns a payment mapping suitable for `Player#pay_mana`.
    def choose_mana_payment(game, cost, available)
      raise NotImplementedError, "#{self.class} must implement #choose_mana_payment"
    end

    # Answer a pending `Choice` (see `lib/magic/choice.rb` and its
    # subclasses). Returns whatever `Stack#resolve_choice!` expects for that
    # choice's kind.
    def resolve_choice(game, choice)
      raise NotImplementedError, "#{self.class} must implement #resolve_choice"
    end
  end
end
