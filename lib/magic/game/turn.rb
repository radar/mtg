module Magic
  class Game
    class Turn
      extend Forwardable

      attr_reader :game, :turn_player, :number, :events, :combat, :actions

      def active_player
        turn_player unless turn_player.lost? && game.multiplayer?
      end

      def declarer_left!(player)
        @attack_payment&.irreversible!
        @declarers&.delete(player)
        return unless declaration_player == player

        @declaration_player = @declarers.shift
        reset_declarations!
        game.grant_priority!(active_player) unless declaration_player
      end

      def prevent_attacks! = @attacks_prevented = true

      def attacks_prevented? = !!@attacks_prevented

      # "Damage can't be prevented this turn." A Turn lasts one turn, so the flag needs no reset.
      def damage_cant_be_prevented! = @damage_cant_be_prevented = true

      def damage_cant_be_prevented? = !!@damage_cant_be_prevented

      def_delegators :@game, :logger, :battlefield, :emblems, :players, :settle!, :add_effect
      def_delegators :@combat, :declare_attacker, :declare_blocker, :choose_attacker_target, :can_block?, :illegal_block_reason,
        :assign_blocker_damage, :assign_combat_damage, :attacks, :attacking?, :blocking?

      state_machine :step, initial: :beginning do

        after_transition do |turn, transition|
          turn.logger.debug "STEP: #{transition.from} -> #{transition.to}"
          turn.players.each(&:empty_mana_pool!) unless transition.from == "beginning"
          turn.grant_step_priority!
        end
        event :untap do
          transition beginning: :untap
        end

        after_transition to: :untap do |turn|
          turn.battlefield.phased_out.permanents.controlled_by(turn.active_player).each(&:phase_in!)
          turn.untap_step_permanents.each(&:untap_during_untap_step)
          turn.untap_during_other_players_untap_step!
        end

        after_transition to: :upkeep do |turn|
          turn.notify!(
            Events::BeginningOfUpkeep.new(player: turn.active_player)
          )
          turn.checkpoint!
        end

        after_transition to: :draw do |turn|
          turn.notify!(Events::DrawStep.new(player: turn.active_player))
          turn.add_effect(Effects::DrawCards.new(source: turn.active_player, player: turn.active_player)) if turn.active_player
          turn.checkpoint!
        end

        after_transition to: :first_main do |turn|
          turn.notify!(
            Events::FirstMainPhase.new(active_player: turn.active_player)
          )
          turn.checkpoint!
        end

        after_transition to: :beginning_of_combat do |turn|
          turn.notify!(
            Events::BeginningOfCombat.new(active_player: turn.active_player)
          )
          turn.checkpoint!
        end

        after_transition to: :second_main do |turn|
          turn.notify!(
            Events::SecondMainPhase.new(active_player: turn.active_player)
          )
          turn.checkpoint!
        end

        before_transition from: :declare_blockers, to: :combat_damage do |turn|
          turn.combat.validate_blocks! unless turn.game.enforce_priority?
        end

        after_transition to: :combat_damage do |turn|
          turn.deal_combat_damage
        end

        after_transition from: :declare_attackers, to: :declare_blockers do |turn|
          turn.final_attackers_declared! unless turn.game.enforce_priority?
        end

        after_transition from: :finalize_attackers do |turn|
          turn.final_attackers_declared!
        end

        before_transition from: :end_of_combat, to: :second_main do |turn|
          turn.combat.attacks.clear
        end

        after_transition from: :end_of_combat, to: :beginning_of_combat do |turn|
          turn.consume_additional_combat!
        end

        after_transition to: :end do |turn|
          turn.notify!(
            Events::BeginningOfEndStep.new(active_player: turn.active_player)
          )
          turn.checkpoint!
        end

        after_transition to: :cleanup do |turn|
          turn.begin_cleanup!
        end

        event :upkeep do
          transition untap: :upkeep
        end

        event :draw do
          transition upkeep: :end, if: -> (turn) { turn.in_additional_beginning_phase? && turn.skip_draw? }
          transition upkeep: :first_main, if: :skip_draw?
          transition upkeep: :draw
        end

        event :first_main do
          transition draw: :first_main
        end

        event :beginning_of_combat do
          transition first_main: :beginning_of_combat
        end

        event :declare_attackers do
          transition beginning_of_combat: :declare_attackers
        end

        event :attackers_declared do
          transition declare_attackers: :declare_blockers
        end

        event :finalize_attackers do
          transition declare_attackers: :finalize_attackers
        end

        event :attackers_finalized do
          transition declare_attackers: :declare_blockers
          transition finalize_attackers: :declare_blockers
        end

        event :regular_damage do
          transition combat_damage: :combat_damage
        end

        event :combat_damage do
          transition declare_blockers: :combat_damage
        end

        event :end_of_combat do
          transition declare_attackers: :end_of_combat, unless: -> (turn) { turn.combat.attackers_declared? }
          transition combat_damage: :end_of_combat
        end

        event :second_main do
          transition end_of_combat: :beginning_of_combat, if: :additional_combat_pending?
          transition end_of_combat: :second_main
        end

        event :end do
          transition second_main: :end
          transition all => :end
        end

        event :cleanup do
          transition [:end, :cleanup] => :cleanup
        end

        # "End the turn" (rule 723): straight to the cleanup step, skipping everything in between.
        event :skip_to_cleanup do
          transition all - [:cleanup] => :cleanup
        end

        # An additional beginning phase (Shadow of the Second Sun) runs untap, upkeep and draw again after the
        # postcombat main phase, then the turn continues with its end step.
        event :additional_beginning_phase do
          transition second_main: :untap
        end

        after_transition on: :additional_beginning_phase do |turn|
          turn.begin_additional_beginning_phase!
        end
      end

      def initialize(number: 1, game: Magic::Game.new, active_player: Magic::Player.new)
        @number = number
        @game = game
        @turn_player = active_player
        @actions = []
        @events = EventLog.new
        @additional_combats = 0
        @additional_beginning_phases = 0
        @in_additional_beginning_phase = false
        @combat = CombatPhase.new(game: game)
        @combat_damage_exceptions = nil
        super()
      end

      # "Creatures without flying can't block this turn" (Sundering Eruption): a turn-wide rule, so it covers creatures
      # that enter later and checks flying at the moment of blocking.
      def prevent_nonflyers_from_blocking!
        @nonflyers_cant_block = true
      end

      def nonflyers_cant_block? = @nonflyers_cant_block == true

      # "Prevent all combat damage that would be dealt this turn by non-Spider creatures" (Arachnogenesis): creatures
      # without one of +creature_types+ deal no combat damage for the rest of this turn. (Stored as plain data: games are
      # copied with Marshal, which can't copy a block.)
      def prevent_combat_damage_except_from(*creature_types)
        @combat_damage_exceptions = ((@combat_damage_exceptions || []) + creature_types).uniq
      end

      def combat_damage_prevented_from?(source)
        return false unless @combat_damage_exceptions

        @combat_damage_exceptions.none? { |creature_type| source.type?(creature_type) }
      end

      # Rules 502.4, 514.3: nobody receives priority in the untap step, and normally not in cleanup.
      NO_PRIORITY_STEPS = %i[beginning untap cleanup].freeze

      # The event that leaves each step once all players have passed in succession with an empty stack.
      NEXT_STEP_EVENTS = {
        beginning: :untap,
        untap: :upkeep,
        upkeep: :draw,
        draw: :first_main,
        first_main: :beginning_of_combat,
        beginning_of_combat: :declare_attackers,
        declare_attackers: :attackers_declared!,
        finalize_attackers: :attackers_finalized,
        declare_blockers: :combat_damage,
        combat_damage: :end_of_combat,
        end_of_combat: :second_main,
        second_main: :end,
        end: :cleanup,
      }.freeze

      # What happens at each step boundary. Normally: resolve everything that is queued
      # (settle!). With enforce_priority the players must be able to respond, so only
      # SBAs and trigger queueing run, then the active player receives priority.
      def checkpoint!
        if game.enforce_priority?
          game.receive_priority!(active_player)
        else
          game.settle!
        end
      end

      # The active player's permanents that untap during the untap step. Static abilities answering
      # `cannot_untap_during_untap_step(permanents, active_player)` (Winter Moon) return the permanents that must stay
      # tapped, chosen from the active player's permanents.
      def untap_step_permanents
        permanents = battlefield.permanents.controlled_by(active_player).to_a
        battlefield.static_abilities.select { _1.respond_to?(:cannot_untap_during_untap_step) }.each do |ability|
          permanents -= ability.cannot_untap_during_untap_step(permanents, active_player)
        end
        permanents
      end

      # "Untap each creature you control during each other player's untap step" (Prop Room): static abilities answering
      # `untaps_during_untap_step_of?(permanent, active_player)` untap permanents that belong to someone else's turn.
      def untap_during_other_players_untap_step!
        abilities = battlefield.static_abilities.select { _1.respond_to?(:untaps_during_untap_step_of?) }
        return if abilities.empty?

        battlefield.permanents.not_controlled_by(active_player).each do |permanent|
          permanent.untap_during_other_players_untap_step if abilities.any? { _1.untaps_during_untap_step_of?(permanent, active_player) }
        end
      end

      def grant_step_priority!
        if game.enforce_priority? && (step?(:declare_attackers) || step?(:declare_blockers))
          begin_declarations!
        elsif NO_PRIORITY_STEPS.include?(step.to_sym)
          game.revoke_priority!
        else
          game.grant_priority!(active_player)
        end
      end

      # "End the turn." (Time Stop, rule 723): every spell on the stack is exiled (the resolving one too, `resolving:`)
      # and every ability on it removed, combat ends, and the turn skips straight to its cleanup step, where the
      # active player discards down to their maximum hand size, damage wears off and "this turn" effects end.
      def end_the_turn!(resolving: nil)
        game.stack.exile!
        resolving.exile_instead_of_graveyard = true if resolving.respond_to?(:exile_instead_of_graveyard=)
        combat.attacks.map(&:attacker).each { combat.remove_from_combat(_1) }
        skip_to_cleanup
      end

      # Moves to the next step of the turn. Called by Game#pass_priority! when every
      # player has passed with an empty stack.
      def skip_draw?
        game.skip_opening_draw? || active_player&.skips_draw_step?
      end

      def begin_cleanup!
        @declaration_player = nil
        @cleanup_waiting = true
        active_player&.discard_down_to_maximum_hand_size! unless active_player&.lost?
        finish_cleanup! unless game.stack.pending_choices? || game.stack.resolving?
      end

      def cleanup_waiting? = @cleanup_waiting

      # 514.1–3: finish discarding before damage and temporary effects expire.
      # Even a state-based action without a trigger opens a priority window.
      def finish_cleanup!
        @cleanup_waiting = false
        game.event_listeners.delete_if { |listener| listener.is_a?(DelayedTrigger) && !listener.until_turn_of }
        players.each(&:expire_turn_effects!)
        game.play_permissions.expire_turn_effects!
        battlefield.cleanup
        if game.check_state_based_actions! || !game.stack.empty?
          game.grant_priority!(active_player)
        else
          game.revoke_priority!
        end
      end

      def advance_step!
        raise "Declarations incomplete" if declaration_player
        return regular_damage! if step?(:combat_damage) && @regular_damage_pending
        return cleanup! if step?(:cleanup)
        event = NEXT_STEP_EVENTS.fetch(step.to_sym) { raise "No next step after #{step}" }
        if step.to_sym == :second_main && additional_beginning_phase_pending?
          additional_beginning_phase
        elsif step.to_sym == :draw && in_additional_beginning_phase?
          self.end
        elsif event == :attackers_declared!
          if game.enforce_priority?
            return combat.attackers_declared? ? attackers_finalized! : end_of_combat!
          end
          combat.validate_attackers!(active_player)
          combat.attackers_declared? ? attackers_declared! : end_of_combat
        else
          public_send(event)
        end
      end

      def queue_additional_combat!
        @additional_combats += 1
      end

      def additional_combat_pending?
        @additional_combats.positive?
      end

      def consume_additional_combat!
        @combat = CombatPhase.new(game: game)
        @additional_combats -= 1
      end

      def queue_additional_beginning_phase!
        @additional_beginning_phases += 1
      end

      def additional_beginning_phase_pending?
        @additional_beginning_phases.positive?
      end

      def in_additional_beginning_phase?
        @in_additional_beginning_phase
      end

      def begin_additional_beginning_phase!
        @additional_beginning_phases -= 1
        @in_additional_beginning_phase = true
      end

      def take_action(action)
        reason = action.illegal_reason || game.priority_reason(action)
        raise IllegalAction.new(action, reason) if reason

        if declaration_player && !action.is_a?(Actions::Concede)
          if action.is_a?(Actions::DeclareAttacker)
            raise IllegalAction.new(action, "attack costs are locked") if @locked_tax
            @proposed[action.attacker] = action
            return
          elsif action.is_a?(Actions::DeclareBlocker)
            @proposal.declare_blocker(action.blocker, attacker: action.attacker, notify: false)
            @proposed[[action.blocker, action.attacker]] = action
            return
          elsif !action.is_a?(Actions::ActivateManaAbility) || action.player != declaration_player || !attack_payment_pending?
            raise IllegalAction.new(action, "combat declarations in progress")
          end
          lock_attack_cost!
          result = perform_action(action)
          game.payment_transaction&.complete!
          return result
        end
        logger.debug "ACTION: #{action.inspect}"
        perform_action(action)
        game.payment_transaction&.complete!
        game.priority_action_taken!(action)
        game.state_based_actions_checkpoint!
      end

      # Nested actions can inspect the current action while it is being performed.
      # A rejected proposal must not count toward this turn's action limits.
      def perform_action(action)
        index = @actions.size
        @actions << action
        action.perform
      rescue StandardError
        @actions.delete_at(index)
        raise
      end
      private :perform_action

      def take_actions(*actions)
        actions.each { take_action(_1) }
      end

      attr_reader :declaration_player, :proposal

      def attacker_slots_full?
        return true if @locked_tax

        limit = combat.attacker_limit(active_player)
        limit && @proposed.size >= limit
      end

      def defender_slots_full?(target)
        limit = combat.defender_limits(active_player)[target]
        limit && @proposed.values.count { _1.target == target } >= limit
      end

      def proposed_attacker?(creature)
        @proposed&.key?(creature)
      end

      def begin_declarations!
        game.revoke_priority!
        @declarers = if step?(:declare_attackers)
          [active_player].compact.reject(&:lost?)
        else
          game.turn_order & attacks.map(&:defending_player)
        end
        @declaration_player = @declarers.shift
        @submitted = []
        reset_declarations!
        checkpoint! unless declaration_player
      end

      def reset_declarations!
        cancel_attack_payment!
        @proposed = {}
        @proposal = CombatPhase.new(game: game)
        return if step?(:declare_attackers)

        attacks.each do |attack|
          @proposal.attacks << CombatPhase::Attack.new(attacker: attack.attacker, target: attack.target)
        end
        @submitted.each { |a| @proposal.declare_blocker(a.blocker, attacker: a.attacker, notify: false) }
      end

      attr_reader :attack_payment

      # 508.1h–i. Freeze the cost before activating the first mana ability.
      def lock_attack_cost!
        return if @locked_tax

        proposed_combat
        @locked_tax = @proposed.values.sum(&:attack_tax)
        @attack_payment = PaymentTransaction.new(game, {})
      end

      def cancel_attack_payment!
        @attack_payment.restore! if @attack_payment && active_player&.agent&.reverse_attack_mana?(game) != false
        @attack_payment = @locked_tax = nil
      end

      def attack_payment_pending?
        return false unless declaration_player && step?(:declare_attackers)

        tax = @locked_tax || @proposed.values.sum(&:attack_tax)
        tax.positive? && !Costs::Mana.new(generic: tax).can_pay?(declaration_player)
      end

      def finish_declarations!
        raise "No declaration pending" unless declaration_player
        raise "A choice is pending" if game.stack.pending_choices?
        step?(:declare_attackers) ? commit_attackers! : commit_blockers!
      end

      def proposed_combat
        group = @proposed.values
        candidate = CombatPhase.new(game: game)
        group.each do |action|
          reason = action.illegal_reason
          raise IllegalAction.new(action, reason) if reason
          candidate.attacks << CombatPhase::Attack.new(attacker: action.attacker, target: action.target)
        end
        candidate.validate_attackers!(active_player)
        candidate
      end

      def commit_attackers!
        group = @proposed.values
        candidate = begin
          proposed_combat
        rescue CombatPhase::IllegalAttack, IllegalAction
          cancel_attack_payment!
          raise
        end
        tax = @locked_tax || group.sum(&:attack_tax)
        if tax.positive?
          cost = Costs::Mana.new(generic: tax)
          unless cost.can_pay?(active_player)
            cancel_attack_payment!
            raise CombatPhase::IllegalAttack, "Cannot pay attack costs"
          end
          cost.auto_pay(player: active_player)
          cost.finalize!(active_player)
        end
        @attack_payment = @locked_tax = nil
        @declaration_player = nil
        @actions.concat(group)
        @combat = candidate
        group.each { |a| a.attacker.tap! unless a.attacker.vigilant? }
        return checkpoint! if group.empty?

        publish_attackers!
      end

      def commit_blockers!
        proposal.validate_blocks!(declaration_player)
        @submitted.concat(@proposed.values)
        @declaration_player = @declarers.shift
        return reset_declarations! if declaration_player

        @actions.concat(@submitted)
        @submitted.each { |a| combat.attack_for_attacker(a.attacker).declare_blocker(a.blocker) }
        @submitted.each { |a| game.notify!(Events::CreatureBlocked.new(attacker: a.attacker, blocker: a.blocker)) }
        checkpoint!
      end

      private :proposed_combat, :commit_attackers!, :commit_blockers!

      def attackers_declared!
        combat.validate_attackers!(active_player)
        publish_attackers!
      end

      def publish_attackers!
        combat.attacks.each do |attack|
          attack_declared = Events::AttackDeclared.new(
            active_player: active_player,
            turn: number,
            attack: attack,
          )
          notify!(attack_declared)
        end

        notify!(Events::PreliminaryAttackersDeclared.new(
          active_player: active_player,
          turn: number,
          attacks: attacks,
        ))
        return final_attackers_declared! if game.enforce_priority?
        checkpoint!

        if combat.attackers_without_targets?
          finalize_attackers!
        else
          attackers_finalized!
        end
      end

      def final_attackers_declared!
        notify!(Events::FinalAttackersDeclared.new(
          active_player: active_player,
          turn: number,
          attacks: attacks,
        ))
        game.notify!(*attacks.map { Events::CreatureAttacked.new(attacker: _1.attacker, target: _1.target) })
        checkpoint!
      end

      def deal_combat_damage
        if !@regular_damage_pending && combat.first_strike_step?
          combat.deal_first_strike_damage
          @regular_damage_pending = true
          checkpoint!
          return if game.enforce_priority?
        end
        @regular_damage_pending = false
        combat.deal_combat_damage
        checkpoint!
      end

      # 603.10a: creatures leaving together see each other's deaths, even
      # after an earlier zone move has unsubscribed one of them.
      def with_leaving_listeners
        previous = @leaving_listeners
        @leaving_listeners = game.event_listeners.dup
        game.with_simultaneous_sources { yield }
      ensure
        @leaving_listeners = previous
      end

      def notify!(*events)
        events.each do |event|
          logger.debug "EVENT: #{event.inspect}"
          track_event(event)
          next unless event

          leaving = event.is_a?(Events::CreatureDied) || event.is_a?(Events::LeftTheBattlefield) || event.is_a?(Events::PermanentSacrificed)
          listeners = (leaving && @leaving_listeners) || game.event_listeners.dup
          listeners.each do |listener|
            next if listener.is_a?(Permanent) && listener.phased_out?

            listener.receive_event(event)
          end
        end
      end

      def spells_cast
        events.select { |event| event.is_a?(Events::SpellCast) }
      end

      def main_phase?
        step?(:first_main) || step?(:second_main)
      end

      def can_cast_sorcery?(player)
        game.stack.empty? && active_player == player && main_phase?
      end

      def life_gained_by_player(player)
        events.select { |event| event.is_a?(Events::LifeGain) && event.player == player }.sum(&:life)
      end

      def life_lost_by_player(player)
        events.select { |event| event.is_a?(Events::LifeLoss) && event.player == player }.sum(&:life)
      end

      # "If an opponent lost life this turn" (Bloomburrow's Lizards).
      def opponent_lost_life?(player)
        game.opponents(player).any? { life_lost_by_player(_1).positive? }
      end

      def mana_spent_by_player(player)
        events.select { |event| event.is_a?(Events::ManaSpent) && event.player == player }.sum(&:amount)
      end

      # Total {E} the player has paid this turn ("if you've paid or lost four or more {E} this turn").
      def energy_paid_by_player(player)
        events.select { |event| event.is_a?(Events::EnergyPaid) && event.player == player }.sum(&:amount)
      end

      private


      def track_event(event)
        @events << event
      end
    end
  end
end
