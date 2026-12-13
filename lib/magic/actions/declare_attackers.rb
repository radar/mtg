# frozen_string_literal: true

module Magic
  module Actions
    # Declares a whole attack at once (rule 508.1), where `DeclareAttacker` declares one creature at a time.
    # Asks one `Questions::Assign` question, `:attackers` (`{ attacker => player or planeswalker }`). The
    # answer is checked as a set before anything is declared (`CombatPhase#proposed_attacks_illegal_reason`:
    # each pair, then goad's "attacks each combat if able" and "can't attack alone"), so an illegal attack
    # is rejected as a whole and the question can be asked again. `#perform` then declares each pair through
    # `Player#declare_attacker`, so `DeclareAttacker`'s legality checks and attack tax still apply.
    #
    # An empty answer declares no attackers. Either way the player has made their declaration for this
    # combat, and `Game#legal_actions` stops offering it.
    class DeclareAttackers < Action
      def uses_priority? = false

      attr_reader :assignment

      def inspect
        "#<Actions::DeclareAttackers #{assignment&.map { |attacker, target| "#{attacker.name} -> #{target.name}" }&.join(', ')}>"
      end

      # The creatures that could attack something right now.
      def possible_attackers
        player.creatures.select do |creature|
          targets.any? { |target| DeclareAttacker.new(game: game, player: player, attacker: creature, target: target).legal? }
        end
      end

      # What can be attacked: each opponent and the planeswalkers they control.
      def targets
        game.opponents(player).flat_map { |opponent| [opponent, *opponent.planeswalkers] }
      end

      def illegal_reason
        turn = game.current_turn
        return "it is not the declare attackers step" unless turn.step?(:declare_attackers)
        return "it is not #{player.inspect}'s turn" unless turn.active_player == player
        return "#{player.inspect} has already declared attackers" if turn.combat.assignment_made?(:attacks, player)
        return "attackers have already been declared" if turn.combat.attackers_declared?
        return unless assignment

        turn.combat.proposed_attacks_illegal_reason(player, pairs)
      end

      def perform
        game.current_turn.combat.assignment_made!(:attacks, player)
        pairs.each { |attacker, target| player.declare_attacker(attacker: attacker, target: target) }
      end

      private

      def pairs = Questions::Assign.pairs(assignment || {})

      def questions
        [Questions::Assign.new(id: :attackers, prompt: "Declare attackers", options: possible_attackers, choices: targets)]
      end

      def apply_answer(question, answer)
        return super unless question.id == :attackers

        reason = game.current_turn.combat.proposed_attacks_illegal_reason(player, Questions::Assign.pairs(answer))
        raise Game::CombatPhase::IllegalAttack, reason if reason

        @assignment = answer.dup
      end

      def answer_errors = [Game::CombatPhase::IllegalAttack]
    end
  end
end
