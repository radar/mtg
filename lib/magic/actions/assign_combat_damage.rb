# frozen_string_literal: true

module Magic
  module Actions
    # Rule 510.1c-d: the attacking player chooses how a blocked attacker divides its combat damage among the
    # creatures blocking it and, with trample, what it attacks. Asks one `Questions::Distribute` question,
    # `:damage` (`{ recipient => amount }`, adding up to the attacker's power; `min_each` 0). The question's
    # `default` is the division the engine makes when nobody chooses (`CombatPhase#default_damage_assignment`),
    # so an agent with no preference can answer with it.
    #
    # The answer is checked as the assignment would be (`CombatPhase#damage_assignment_illegal_reason`:
    # trample needs lethal damage on every blocker first) and only made in `#perform`, through
    # `CombatPhase#assign_combat_damage`. `Game#legal_actions` offers it in the declare blockers step for an
    # attacker with more than one blocker, or with trample and a blocker, until a division is chosen.
    class AssignCombatDamage < Action
      def uses_priority? = false

      attr_reader :attacker, :assignment

      def initialize(attacker:, **args)
        @attacker = attacker
        super(**args)
      end

      def inspect
        "#<Actions::AssignCombatDamage attacker: #{attacker.name}>"
      end

      # Whether there is a division to choose for +attacker+: it is blocked by more than one creature, or it
      # has trample and is blocked.
      def self.choice_for?(attack)
        blockers = attack.remaining_blockers
        attack.blocked? && attack.damage_assignment.nil? && attack.attacker.combat_damage_amount.positive? &&
          (blockers.size > 1 || (blockers.any? && attack.attacker.trample?))
      end

      def illegal_reason
        turn = game.current_turn
        return "it is not the declare blockers step" unless turn.step?(:declare_blockers)
        return "#{player.inspect} does not control #{attacker.name}" unless attacker.controller == player

        attack = turn.combat.attack_for_attacker(attacker)
        return "#{attacker.name} isn't attacking" unless attack
        return "#{attacker.name} has no damage to divide" unless assignment || self.class.choice_for?(attack)
        return unless assignment

        turn.combat.damage_assignment_illegal_reason(attacker, assignment)
      end

      def perform
        game.current_turn.combat.assign_combat_damage(attacker, assignment)
      end

      private

      def questions
        combat = game.current_turn.combat
        attack = combat.attack_for_attacker(attacker)
        recipients = attack.remaining_blockers
        recipients += [attack.target] if attacker.trample? && attack.target
        [Questions::Distribute.new(
          id: :damage,
          prompt: "Divide #{attacker.name}'s combat damage",
          options: recipients,
          total: attacker.combat_damage_amount,
          min_each: 0,
          default: combat.default_damage_assignment(attacker),
        )]
      end

      def apply_answer(question, answer)
        return super unless question.id == :damage

        reason = game.current_turn.combat.damage_assignment_illegal_reason(attacker, answer)
        raise Game::CombatPhase::IllegalDamageAssignment, reason if reason

        @assignment = answer.dup
      end

      def answer_errors = [Game::CombatPhase::IllegalDamageAssignment]
    end
  end
end
