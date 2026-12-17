module Magic
  class Game
    # Rule 704: state-based actions.
    #
    # `perform!` runs a single pass over every rule and returns true if any of them
    # changed the game. `Game#check_state_based_actions!` repeats passes until one changes nothing.
    #
    # Rules that need a player decision (the legend rule) queue a `Choice` instead of acting. Queuing a
    # choice does not count as a change, so the loop still terminates.
    class StateBasedActions
      POISON_COUNTERS_TO_LOSE = 10

      attr_reader :game

      def initialize(game:)
        @game = game
      end

      # Collect every applicable action before moving anything. A legend can
      # be chosen to stay even if another rule will put it in the graveyard.
      def perform!
        @legend_deaths = []
        return false if queue_legend_rule_choices

        commit!
      end

      def keep!(permanents, target)
        raise ArgumentError, "Choose one of these legendary permanents" unless permanents.include?(target)

        @legend_deaths.concat(permanents - [target])
        commit! unless game.choices.any? { _1.is_a?(Choice::LegendRule) }
      end

      private

      def commit!
        losers = losing_players
        returns = game.commander? ? (game.remaining_players - losers).flat_map(&:commander_returns) : []
        game.players.each(&:clear_empty_library_attempt!)
        creatures = game.battlefield.creatures
        zero = creatures.select { |creature| creature.toughness <= 0 && !creature.copy_choice_pending? }
        planeswalkers = game.battlefield.planeswalkers.select { _1.loyalty <= 0 }
        bestowed, auras = illegal_auras.partition(&:bestowed?)
        equipment = illegal_equipment
        graveyard = zero | planeswalkers | auras | @legend_deaths
        lethal = (creatures - graveyard).select { _1.lethally_damaged? && !_1.indestructible? }
        creatures.each(&:clear_deathtouch_damage!)
        pairs = counter_pairs
        tokens = misplaced_tokens

        losers.each(&:lose!)
        returns.each { _1.move_zone!(to: game.command_zone) }
        unless graveyard.empty? && lethal.empty?
          game.simultaneous_zone_changes do
            graveyard.each { _1.put_into_graveyard! if _1.zone&.battlefield? }
            lethal.each { |creature| creature.destroy! if creature.zone&.battlefield? }
          end
        end
        (bestowed | equipment).each(&:detach!)
        pairs.each do |permanent, count|
          next unless permanent.zone&.battlefield?

          permanent.take_counters!(Counters::Plus1Plus1, amount: count)
          permanent.take_counters!(Counters::Minus1Minus1, amount: count)
        end
        tokens.each { |zone, token| zone.remove(token) }

        [returns, losers, graveyard, lethal, bestowed, equipment, pairs, tokens].any?(&:any?)
      end

      # Rules 704.5a–c
      def losing_players
        game.players.reject(&:lost?).select(&:can_lose?).select do |player|
          (player.life <= 0 && player.permanents.none? { _1.card.prevents_losing_at_zero_life? }) ||
            player.commander_damage.values.any? { _1 >= 21 } ||
            player.drew_from_empty_library? ||
            player.counters.of_type(Counters::Poison).count >= POISON_COUNTERS_TO_LOSE
        end
      end

      # A bestowed Aura becomes a creature again instead (702.103f).
      def illegal_auras
        game.battlefield.permanents.select { |permanent| aura?(permanent) && !legally_enchanting?(permanent) }
      end

      # Rules 704.5n and 702.16d
      def illegal_equipment
        game.battlefield.permanents.select do |permanent|
          host = permanent.attached_to
          next false unless host
          next true if permanent.creature? || (!equipment?(permanent) && !aura?(permanent) && !permanent.type?("Fortification"))

          equipment?(permanent) && (!attached_to_legal_host?(permanent) || !host.creature? || host.protected_from?(permanent))
        end
      end

      # Rule 704.5q
      def counter_pairs
        game.battlefield.permanents.filter_map do |permanent|
          plus = permanent.counters.of_type(Counters::Plus1Plus1).count
          next if plus.zero?

          minus = permanent.counters.of_type(Counters::Minus1Minus1).count
          [permanent, [plus, minus].min] if minus.positive?
        end
      end

      def misplaced_tokens
        zones = game.players.flat_map { |player| [player.hand, player.library, player.graveyard, player.exile] }
        zones << game.exile
        zones.flat_map { |zone| zone.cards.filter_map { |card| [zone, card] if card&.token? } }
      end

      def queue_legend_rule_choices
        return true if game.choices.any? { _1.is_a?(Choice::LegendRule) }

        legends = game.battlefield.permanents.select(&:legendary?)
        groups = legends.group_by { [_1.controller, _1.name] }.values.select { _1.size > 1 }
        return false if groups.empty?

        # Choices are prepended, so enqueue in reverse APNAP order.
        order = game.players.rotate(game.players.index(game.current_turn.active_player) || 0)
        groups.sort_by { order.index(_1.first.controller) }.reverse_each do |permanents|
          game.add_choice(Choice::LegendRule.new(player: permanents.first.controller, permanents: permanents, actions: self))
        end
        true
      end

      def aura?(permanent)
        permanent.type?("Aura")
      end

      def equipment?(permanent)
        permanent.type?("Equipment")
      end

      def legally_enchanting?(aura)
        return false unless attached_to_legal_host?(aura)

        host = aura.attached_to
        return false if host.protected_from?(aura)

        !aura.card.respond_to?(:can_enchant?) || aura.card.can_enchant?(host, aura: aura)
      end

      # An attachment's host is legal while it is a player (e.g. a Curse) or still on the battlefield.
      def attached_to_legal_host?(permanent)
        host = permanent.attached_to
        !host.nil? && (host.player? || !host.zone.nil?)
      end
    end
  end
end
