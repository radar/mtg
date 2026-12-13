# frozen_string_literal: true

module Magic
  module Actions
    # Declares all of a defending player's blocks at once (rule 509.1), where `DeclareBlocker` declares one
    # (blocker, attacker) pair at a time. Asks one `Questions::Assign` question, `:blocks`
    # (`{ blocker => attacker }`, or an Array of attackers for a creature that can block more than one).
    #
    # The answer is checked as a set before anything is declared
    # (`CombatPhase#proposed_blocks_illegal_reason`: each pair as it would be declared, how many attackers a
    # creature may block and how many creatures may block an attacker, then menace, "must be blocked if able"
    # and "can't block alone"), so a menace attacker blocked by one creature is rejected without leaving a
    # half-made block behind, and the question can be asked again. `#perform` then declares each pair through
    # `Player#declare_blocker`.
    #
    # An empty answer declares no blocks. Either way the player has made their declaration for this combat,
    # and `Game#legal_actions` stops offering it.
    class DeclareBlockers < Action
      def uses_priority? = false

      attr_reader :assignment

      def inspect
        "#<Actions::DeclareBlockers #{pairs.map { |blocker, attacker| "#{blocker.name} -> #{attacker.name}" }.join(', ')}>"
      end

      # The attackers this player is defending against.
      def attackers
        game.current_turn.combat.attacks_against(player).map(&:attacker)
      end

      # This player's creatures that could block at least one of those attackers.
      def possible_blockers
        combat = game.current_turn.combat
        player.creatures.select do |creature|
          attackers.any? { |attacker| combat.can_block?(attacker: attacker, blocker: creature) }
        end
      end

      def illegal_reason
        turn = game.current_turn
        return "it is not the declare blockers step" unless turn.step?(:declare_blockers)
        return "#{player.inspect} isn't being attacked" if attackers.empty?
        return "#{player.inspect} has already declared blockers" if turn.combat.assignment_made?(:blocks, player)
        return unless assignment

        turn.combat.proposed_blocks_illegal_reason(player, pairs)
      end

      def perform
        game.current_turn.combat.assignment_made!(:blocks, player)
        pairs.each { |blocker, attacker| player.declare_blocker(blocker: blocker, attacker: attacker) }
      end

      private

      def pairs = Questions::Assign.pairs(assignment || {})

      def questions
        blockers = possible_blockers
        max_each = blockers.map(&:maximum_attackers_blocked).max || 1
        [Questions::Assign.new(id: :blocks, prompt: "Declare blockers", options: blockers, choices: attackers, max_each: max_each)]
      end

      def apply_answer(question, answer)
        return super unless question.id == :blocks

        reason = game.current_turn.combat.proposed_blocks_illegal_reason(player, Questions::Assign.pairs(answer))
        raise Game::CombatPhase::IllegalBlock, reason if reason

        @assignment = answer.dup
      end

      def answer_errors = [Game::CombatPhase::IllegalBlock]
    end
  end
end
