# frozen_string_literal: true

module Magic
  # Roadmap C2b: enumerates the actions +player+ could legally attempt right
  # now. Builds candidate `Action` instances (no targets or costs chosen yet
  # -- that's a separate decision, `Agent#choose_targets`/`#choose_mana_payment`)
  # and keeps the ones C1's own legality predicate accepts, so this never
  # duplicates `illegal_reason`'s rules.
  #
  # A candidate is kept when `action.legal?` and, where the action class
  # defines `can_perform?` (Cast, PlayLand, Cycle), it can also afford it.
  # `ActivateAbility`, `ActivateLoyaltyAbility` and `DeclareAttacker` have no
  # such affordability check (costs there are too heterogeneous to check
  # generically without choosing targets first -- see roadmap G3), so a
  # legal-but-unaffordable ability can still show up here; paying will fail
  # the same way it would for a caller that tried it directly.
  #
  # `nil` is always included (last), meaning "pass" (see `Magic::Agent#choose_action`).
  class LegalActions
    def initialize(game:, player:)
      @game = game
      @player = player
    end

    def call
      if game.current_turn.declaration_player
        return [nil] unless game.current_turn.declaration_player == player
        if game.current_turn.attack_payment_pending?
          return [*activatable_abilities.grep(Actions::ActivateManaAbility), nil]
        end
        return [*declarable_attackers, *declarable_blockers, nil]
      end
      [*castable_spells, *playable_lands, *cyclable_cards, *unlockable_doors, *turnable_face_up, *suspendable_cards, *ninjutsu_activations, *activatable_abilities, *activatable_loyalty_abilities,
       *declarable_attackers, *declarable_blockers, nil]
    end

    private

    attr_reader :game, :player

    def castable_spells
      cast_candidate_cards.flat_map do |card|
        # A Room is cast as one of its two doors.
        next Cards::Room::SIDES.keys.map { |side| keep(Actions::Cast::Door.new(game: game, player: player, card: card, door: side)) } if card.is_a?(Cards::Room)

        candidates = [keep(Actions::Cast.new(game: game, player: player, card: card))]
        if card.respond_to?(:free_with_commander?) && card.free_with_commander? && player.controls_commander?
          candidates << keep(Actions::Cast.new(game: game, player: player, card: card, pay_nothing: true))
        end
        candidates << keep(Actions::Cast::Impending.new(game: game, player: player, card: card)) if card.respond_to?(:impending_cost)
        candidates << keep(Actions::Cast::Prototyped.new(game: game, player: player, card: card)) if card.prototype_cost
        candidates << keep(Actions::Cast::Bestowed.new(game: game, player: player, card: card)) if card.respond_to?(:bestow_cost)
        candidates << keep(Actions::Cast::Spectacle.new(game: game, player: player, card: card)) if card.respond_to?(:spectacle_cost)
        candidates << keep(Actions::Cast::Overloaded.new(game: game, player: player, card: card)) if card.overload_cost
        candidates << keep(Actions::Cast::Flashback.new(game: game, player: player, card: card)) if card.zone&.graveyard? && card.flashback_cost_now
        candidates << keep(Actions::Cast::Harmonize.new(game: game, player: player, card: card)) if card.zone&.graveyard? && card.harmonize_cost
        candidates
      end.compact
    end

    # Own hand and graveyard, plus the top of the library and everything in exile: the
    # zones `Action#in_permitted_zone?` (via `Cast#illegal_reason`) might allow a cast
    # from, either always (hand) or when some static ability/emblem/play permission says
    # so. Passing every candidate through `legal?` is what actually filters this down.
    def cast_candidate_cards
      [
        *player.hand.cards,
        *game.command_zone.select { _1.owner.equal?(player) },
        *player.graveyard.cards,
        *([player.library.first].compact),
        *(game.exile.cards.to_a | player.exile.cards.to_a),
      ]
    end

    def playable_lands
      fronts = cast_candidate_cards.select { |card| card.land? }.filter_map { |card| keep(Actions::PlayLand.new(game: game, player: player, card: card)) }
      # A modal double-faced card whose back face is a land (a spell // land card) can also be played as that land.
      back_cards = cast_candidate_cards.select { |card| card.double_faced? && card.back_face.land? }
      backs = back_cards.filter_map { |card| keep(Actions::PlayLand.new(game: game, player: player, card: card, face: :back)) }
      # A back face with "you may pay N life" is offered both ways.
      backs += back_cards.select { |card| card.back_face.shock_life }
        .filter_map { |card| keep(Actions::PlayLand.new(game: game, player: player, card: card, face: :back, pay_life: true)) }
      fronts + backs
    end

    def cyclable_cards
      player.hand.cards.select { |card| card.respond_to?(:cycling_cost) && card.cycling_cost }
        .filter_map { |card| keep(Actions::Cycle.new(game: game, player: player, card: card)) }
    end

    def unlockable_doors
      player.permanents.select(&:room?).flat_map do |room|
        room.card.locked_doors.filter_map { |door| keep(Actions::UnlockDoor.new(game: game, player: player, permanent: room, door: door)) }
      end
    end

    def suspendable_cards
      player.hand.cards.select { _1.respond_to?(:suspend_cost) }
        .filter_map { |card| keep(Actions::Suspend.new(game: game, player: player, card: card)) }
    end

    def ninjutsu_activations
      return [] unless Actions::Ninjutsu.after_blockers?(game.current_turn)

      ninjas = player.hand.cards.select { _1.respond_to?(:ninjutsu_cost) }
      attackers = game.current_turn.attacks.map(&:attacker).select { _1.controller == player }
      ninjas.product(attackers).filter_map { |card, attacker| keep(Actions::Ninjutsu.new(game: game, player: player, card: card, attacker: attacker)) }
    end

    def turnable_face_up
      player.permanents.select(&:face_down?).filter_map { |permanent| keep(Actions::TurnFaceUp.new(game: game, player: player, permanent: permanent)) }
    end

    def activatable_abilities
      graveyard_abilities = player.graveyard.cards.flat_map(&:graveyard_abilities)
      [*player.permanents.flat_map(&:activated_abilities), *graveyard_abilities].filter_map do |ability|
        # Mana abilities don't use the stack (`Actions::ActivateManaAbility#uses_priority?`
        # is false) and resolve immediately in `#perform`; `Player#activate_ability` picks
        # the class the same way.
        action_class = ability.is_a?(Magic::ManaAbility) ? Actions::ActivateManaAbility : Actions::ActivateAbility
        keep(action_class.new(game: game, player: player, ability: ability))
      end
    end

    def activatable_loyalty_abilities
      player.planeswalkers.flat_map(&:loyalty_abilities).filter_map do |ability|
        keep(Actions::ActivateLoyaltyAbility.new(game: game, player: player, ability: ability))
      end
    end

    def declarable_attackers
      return [] unless game.current_turn.step?(:declare_attackers) && game.current_turn.active_player == player

      return [] if game.enforce_priority? && game.current_turn.attacker_slots_full?

      player.creatures.flat_map do |attacker|
        opponents = game.opponents(player)
        defenders = opponents + game.battlefield.planeswalkers.select { opponents.include?(_1.controller) }
        defenders.filter_map do |target|
          # Re-declaring an already-attacking creature at the *same* target is legal (it's
          # a no-op retarget -- see DeclareAttacker#illegal_reason), but offering it here
          # would give a "just take the first legal action" agent an action that's always
          # available and never changes anything to loop on forever.
          next if game.enforce_priority? && game.current_turn.proposed_attacker?(attacker)
          next if already_attacking?(attacker, target)
          next if game.enforce_priority? && game.current_turn.defender_slots_full?(target)
          combat = game.current_turn.combat
          next if combat.defender_limits(player).empty? && !combat.optimal_defender?(attacker, target)

          keep(Actions::DeclareAttacker.new(game: game, player: player, attacker: attacker, target: target))
        end
      end
    end

    def already_attacking?(attacker, target)
      game.current_turn.attacks.find { |attack| attack.attacker == attacker }&.target == target
    end

    # One candidate per (attacking creature, potential blocker) pair, for whichever player
    # is asked -- `Actions::DeclareBlocker#illegal_reason` rejects the ones that aren't
    # this player's creatures or aren't legal blocks, so this doesn't need to work out the
    # defending player itself.
    def declarable_blockers
      return [] unless game.current_turn.step?(:declare_blockers)

      game.current_turn.attacks.flat_map do |attack|
        player.creatures.filter_map do |blocker|
          keep(Actions::DeclareBlocker.new(game: game, player: player, blocker: blocker, attacker: attack.attacker))
        end
      end
    end

    def keep(action)
      return nil unless action.legal?
      return nil if action.respond_to?(:can_perform?) && !action.can_perform?
      # illegal_reason deliberately doesn't check {T}-cost payability (see CLAUDE.md
      # "Action Legality" -- it's checked at payment time instead), but an enumeration of
      # what's *currently* activatable has to exclude an already-tapped/summoning-sick
      # source, or a caller that tries the "legal" action gets an IllegalAction from
      # ActivateAbility#pay for a reason this method never surfaced.
      if action.respond_to?(:has_cost?) && action.has_cost?(Costs::SelfTap)
        return nil if action.costs.find { |cost| cost.is_a?(Costs::SelfTap) }.unpayable_reason
      end

      action
    end
  end
end
