module Magic
  module Actions
    class Cast < Action
      extend Forwardable
      include DividedTargeting
      include ResolutionTargets

      class InvalidTarget < StandardError; end
      class InvalidModes < StandardError; end

      def_delegators :@card, :enchantment?, :artifact?, :multi_target?
      attr_reader :card, :targets, :value_for_x, :modes, :additional_costs

      # A spell's controller is the player who cast it (rule 110.2), so a spell and a permanent both answer
      # `controller` ("Its controller creates ..." after either "Counter target spell" or "Destroy target creature").
      def controller = player

      # The class that casts a spell in a given way (`:flashback`, `:harmonize`, `:blitz`, `:evoked`, `:adventure`,
      # `:alternative`, `:impending`, `:spectacle`, `:door` for a Room), or a plain `Cast` for `:normal`. See `Player#cast_as`.
      def self.for_mode(mode)
        {
          normal: Cast,
          flashback: Flashback,
          harmonize: Harmonize,
          escape: Escape,
          blitz: Blitz,
          evoked: Evoked,
          adventure: Adventure,
          alternative: Alternative,
          door: Door,
          impending: Impending,
          prototyped: Prototyped,
          bestowed: Bestowed,
          spectacle: Spectacle,
          overloaded: Overloaded,
        }.fetch(mode) { raise ArgumentError, "unknown way to cast a spell: #{mode.inspect}" }
      end

      # @param by_effect [Boolean] When true, the spell is being cast because an effect instructed it (rebound,
      #   "you may cast it" during resolution), so its zone and timing restrictions are ignored (rule 608.2g)
      # @param pay_life [Boolean] When true, pays life equal to the card's mana value rather than its mana cost, if a
      #   static ability allows that for this card (`may_pay_life_for?`: Demon of Fate's Design)
      # @param pay_nothing [Boolean] When true, pays {0} rather than the card's mana cost, if a static ability allows that
      #   for this card (`may_pay_nothing_for?(card, player)`: Warped Space). It answers `paid_nothing_for_spell!` once
      #   the spell is cast.
      def initialize(card:, value_for_x: nil, controller: card.controller, by_effect: false, pay_life: false, pay_nothing: false, pay_static_alternative: false, **args)
        super(**args)
        @card = card
        @pay_static_alternative = pay_static_alternative
        @pay_life = pay_life
        @pay_nothing = pay_nothing
        @stack_size_at_start = game.stack.count
        @targets = []
        @modes = []
        @additional_costs = printed_additional_costs + granted_additional_costs
        @paid_additional_costs = []
        @by_effect = by_effect
        @value_for_x = value_for_x
      end

      def flashback? = false
      def harmonize? = false
      def escape? = false
      def evoked? = false
      def impending? = false
      def bestowed? = false
      def overloaded? = false
      def adventure? = false

      def inspect
        "#<Actions::Cast card: #{card.name}, player: #{player.inspect}>"
      end
      alias_method :name, :inspect

      def countered!
        game.notify!(Events::SpellCountered.new(spell: card, player: player))
        leave_stack_unresolved!
      end

      def leave_stack_unresolved!
        card.gift_promised = false
        kicker_cost.reset! if kicker_cost.is_a?(Costs::OptionalBehold) || kicker_cost.is_a?(Costs::OptionalBeholdChosenType) || kicker_cost.is_a?(Costs::Gift) || kicker_cost.is_a?(Costs::MultipleKickers)
        card.x_blighted = nil
        if flashback? || harmonize? || card.exile_instead_of_graveyard
          card.exile_instead_of_graveyard = false
          card.exile!
        else
          card.move_to_graveyard!(card.owner)
        end
        # A countered buyback spell isn't bought back (rule 702.27a), and its next cast starts unpaid.
        card.reset_kicker_cost! if card.buyback?
      end

      def return_to_hand!
        card.move_to_hand!(card.owner)
      end

      def exile!
        card.exile!
      end

      def mana_cost=(cost)
        @mana_cost_replaced = true
        @mana_cost =Costs::Mana.new(cost).tap { |mana_cost| mana_cost.for_use = card }
      end

      def mana_cost
        @mana_cost ||= begin
          cost = base_cost

          mana_cost_adjustment_abilities = game.battlefield.static_abilities
          .of_type(Abilities::Static::ManaCostAdjustment)
          .applies_to(card)

          # `cost` (from `card.cost`, at least) is a `Costs::Mana` that lives as long as the
          # card does and is shared by every `Cast` action built for it over the card's
          # life (cast, resolve, bounced back to hand, cast again, ...). `Costs::Mana#dup`
          # is `Object#dup`'s default shallow copy: it shares @balance/@payments (by
          # reference) with the original instead of giving each cast its own, so paying
          # this "fresh" cost mutates the card's cost for every future cast of it too.
          # Building a new Costs::Mana from the face-value cost hash instead keeps that
          # hash the only thing carried over, with balance/payments starting clean. Other
          # alternative-cost objects (Costs::SacrificeAlternativeCost,
          # Costs::ExileCardAndLifeAlternativeCost, ...) don't have this problem the same
          # way and don't share `Costs::Mana`'s `#cost`/`#adjusted_by` shape, so they're
          # just `dup`'d as before.
          fresh_cost = cost.is_a?(Costs::Mana) ? Costs::Mana.new(cost.cost.dup) : cost.dup
          if card.zone.equal?(game.command_zone)
            fresh_cost = Costs::TaxedAlternative.new(fresh_cost) unless fresh_cost.is_a?(Costs::Mana)
            tax = player.commander_tax(card)
            fresh_cost.increase!(generic: tax) if tax.positive?
          end
          cost = mana_cost_adjustment_abilities.each_with_object(fresh_cost) { |ability, cost| ability.apply(cost) }
          cost.adjusted_by(card.self_mana_cost_adjustment) if cost.is_a?(Costs::Mana) && card.self_mana_cost_adjustment
          # {X}{X} (Valgavoth's Onslaught) asks twice X in all.
          cost.x = value_for_x * card.x_multiplier if value_for_x
          cost.for_use = card if cost.is_a?(Costs::Mana)
          cost
        end
      end

      def auto_pay
        mana_cost.auto_pay(player)
      end

      def kicker_cost
        card.kicker_cost
      end

      # "You may pay life equal to a spell's mana value rather than pay its mana cost" (Bolas's Citadel), for a spell
      # cast from the top of the library. Static abilities answer `pays_life_for?(card, player)`.
      def pays_life_instead?
        return false unless plain_cost?
        return true if @pay_life && static_ability_allows?(:may_pay_life_for?)
        return true if card.zone&.exile? && game.play_permissions.pay_life?(card, player)

        card.zone&.library? ? static_ability_allows?(:pays_life_for?) : false
      end

      # "You may pay {0} rather than pay the mana cost" (Warped Space), chosen by casting with `pay_nothing: true`.
      def pays_nothing_instead?
        return false unless plain_cost?
        return false if @pay_life

        @pay_nothing && (commander_free_cast? || static_ability_allows?(:may_pay_nothing_for?))
      end

      def commander_free_cast?
        card.respond_to?(:free_with_commander?) && card.free_with_commander? && player.controls_commander?
      end

      # "You may pay {W}{U}{B}{R}{G} rather than pay the mana cost for spells you cast" (Leyline of Mutation), chosen by
      # casting with `pay_static_alternative: true`: a static ability answers `alternative_cost_for(card, player)` with a
      # `Costs::Mana`, or nil.
      def static_alternative_cost
        return unless @pay_static_alternative && plain_cost?

        game.battlefield.static_abilities.each do |ability|
          next unless ability.respond_to?(:alternative_cost_for)

          cost = ability.alternative_cost_for(card, player)
          return cost if cost
        end
        nil
      end

      # Whether this spell could be cast by paying life (an optional alternative cost, unlike Bolas's Citadel's).
      def may_pay_life?
        plain_cost? && static_ability_allows?(:may_pay_life_for?)
      end

      def life_payment
        pays_life_instead? ? card.mana_value : 0
      end

      def life_payment_allowed?
        total = life_payment + @black_life.to_i * 2
        total.zero? || (!player.life_total_frozen? && player.life >= total)
      end

      def can_perform?
        return false if already_on_stack?
        return false unless life_payment_allowed?
        return false unless castable_from_current_zone?
        return false if !@by_effect && card.cast_prohibited_reason(player)
        return false unless modes_satisfiable?
        return true if mana_cost.zero?

        mana_cost.can_pay?(player)
      end

      def illegal_reason
        return "#{card.name} is a Room, so it is cast as one of its doors" if card.is_a?(Cards::Room) && !casts_as_door?

        unless @by_effect
          return "#{card.name} is a land, and lands are played, not cast" if card.land? && !adventure?
          return "#{card.name} can't be cast while a spell with split second is on the stack" if game.stack.split_second?
          return "#{card.name} is already on the stack" if already_on_stack?
          return "#{card.name} is not in a zone it can be cast from" unless castable_from_current_zone?
          return cost_mode_illegal_reason if cost_mode_illegal_reason
          return "#{card.name} has no mana cost to pay" if no_mana_cost_to_pay?
          return card.cast_prohibited_reason(player) if card.cast_prohibited_reason(player)
          # "Target creature ... If this spell was kicked, instead any number of target creatures ..." (Divine
          # Resilience): how many targets are allowed depends on the kicker, known only once everything is chosen.
          if card.respond_to?(:target_count_illegal_reason) && (reason = card.target_count_illegal_reason(targets.size, kicked: !!kicker_cost&.paid?))
            return reason
          end

          if !instant_speed? && (reason = sorcery_speed_reason)
            return "#{card.name} can only be cast at sorcery speed, but #{reason}"
          end
        end

        return "#{player.inspect} cannot pay #{life_payment} life for #{card.name}" unless life_payment_allowed?

        "#{player.inspect} cannot cast any more spells this turn" if player.spell_cast_limit_reached?
      end

      # Triggers that paying a cost sets off (a creature sacrificed as a cost dying) go on the stack before the spell does,
      # but they don't stop it being cast at sorcery speed: only what was on the stack to begin with does.
      def sorcery_speed_reason
        reason = super
        reason == "the stack is not empty" && @stack_size_at_start.zero? ? nil : reason
      end

      # Instants and spells with flash can be cast any time the player has priority.
      def instant_speed?
        card.instant? || card.flash? || adventure_instant? || @paid_for_flash || (kicker_cost.respond_to?(:grants_flash?) && kicker_cost.grants_flash?) ||
          static_alternative_grants_flash? ||
          static_ability_allows?(:may_cast_with_flash?) || static_ability_allows?(:grants_flash?)
      end

      # "If you cast a spell this way, you may cast it as though it had flash": the static alternative cost in use says so.
      def static_alternative_grants_flash?
        cost = static_alternative_cost
        cost.respond_to?(:grants_flash?) && cost.grants_flash?
      end

      def target_choices
        choices = card.method(:target_choices)
        choices = choices.arity == 1 ? card.target_choices(player) : card.target_choices
      end

      def can_target?(target, index = nil)
        choices = index ? target_choices[index] : target_choices
        # More targets than the spell has slots for ("up to four target cards": a fifth is one too many).
        return false if choices.nil?

        # "target creature with mana value X" (Stolen by the Fae): the card says whether a target fits the X it is cast with.
        return false if card.respond_to?(:target_fits_x?) && !card.target_fits_x?(target, value_for_x || mana_cost.x || 0)

        choices.include?(target) && Targetable.targetable_by?(target, source: card, controller: player, spell: true)
      end

      # A spell that divides an amount among its targets (`divided_amount`, `max_divided_targets`) takes
      # `distribution: { target => amount }` (rule 601.2d); see DividedTargeting.
      def targeting(*targets, distribution: nil)
        if targets.size > 1 && required_single_target?
          raise InvalidTarget, "#{card.name} requires exactly one target"
        end
        if card.respond_to?(:multi_target?) && card.multi_target?
          return multi_target(*targets)
        end

        # "Distribute two +1/+1 counters among one or two target creatures" on two targets: one each is the only division.
        if distribution.nil? && card.respond_to?(:divided_amount) && targets.size == card.divided_amount
          distribution = targets.to_h { [_1, 1] }
        end
        @distribution = divided_distribution(targets, distribution)

        targets.each do |target|
          raise InvalidTarget, "Invalid target for #{card.name}: #{target}" unless can_target?(target)
        end
        # "X target creatures" (Thrive): the number of targets depends on X, which only the cast knows.
        if card.respond_to?(:number_of_targets) && card.number_of_targets(value_for_x || mana_cost.x || 0) != targets.size
          raise InvalidTarget, "#{card.name} needs #{card.number_of_targets(value_for_x || mana_cost.x || 0)} targets, got #{targets.size}"
        end
        if card.respond_to?(:distinct_targets?) && card.distinct_targets? && targets.uniq.size != targets.size
          raise InvalidTarget, "#{card.name} needs different targets"
        end
        remember_targets(targets)
        reprice_for_targets!
        apply_target_cost_increases!
        self
      end

      # "This spell costs {1} less to cast if it targets ...": a card answering `targets_chosen(targets)`
      # learns its targets, and a cost nothing has been paid toward yet is rebuilt to reflect them.
      def reprice_for_targets!
        return unless card.respond_to?(:targets_chosen)

        card.targets_chosen(targets)
        @mana_cost = nil if @mana_cost && @mana_cost.balance == @mana_cost.cost
      end

      # "Spells your opponents cast that target this creature cost {3} more to cast" (Pursued Whale): a static ability
      # answering `cost_increase_for_targeting(card, targets, player)` with the extra generic mana. Only known once the
      # targets are, so the extra must be paid after `targeting` (`pay_mana` again), or the spell can't be cast.
      def apply_target_cost_increases!
        extra = game.battlefield.static_abilities
          .select { |ability| ability.respond_to?(:cost_increase_for_targeting) }
          .sum { |ability| ability.cost_increase_for_targeting(card, targets, player) }
        # The card's own "costs {N} less if it targets ..." (Uneasy Partings): a negative generic change.
        extra += card.cost_change_for_targets(targets) if card.respond_to?(:cost_change_for_targets)
        change = extra - (@target_cost_increase || 0)
        return if change.zero?

        mana_cost.increase_generic!(change)
        @target_cost_increase = extra
      end

      def multi_target(*targets)
        targets.each_with_index do |target, index|
          raise InvalidTarget, "Invalid target for #{card.name}: #{target}" unless can_target?(target, index)
        end
        if card.respond_to?(:distinct_targets?) && card.distinct_targets? && targets.uniq.size != targets.size
          raise InvalidTarget, "#{card.name} needs different targets"
        end
        if card.respond_to?(:targets_legal?) && !card.targets_legal?(targets)
          raise InvalidTarget, "Invalid targets for #{card.name}: #{targets.map(&:name).join(', ')}"
        end

        remember_targets(targets)
        apply_target_cost_increases!
        self
      end

      # Pays the spell's cost: a mana hash for a mana cost, or the card/permanent
      # for a non-mana (flashback/alternative) cost.
      def pay_cost(payment)
        mana_cost.treat_any_color_as_any! if any_color_for_any_cost?
        mana_cost.pay(player:, payment:)
        self
      end
      alias_method :pay_mana, :pay_cost

      def any_color_for_any_cost?
        game.battlefield.static_abilities
          .of_type(Abilities::Static::AnyColorForAnyCost)
          .any? { |ability| ability.controller == player && ability.any_color_for?(card) } ||
          static_ability_allows?(:any_mana_type_for?) || game.play_permissions.any_mana?(card, player)
      end

      # "Mana of any type can be spent to cast that spell" / "cast it without paying its
      # mana cost": static abilities answering for this card and player.
      def static_ability_allows?(method)
        game.battlefield.static_abilities.any? { _1.respond_to?(method) && _1.public_send(method, card, player) }
      end

      def free_from_exile?
        card.zone&.exile? && (static_ability_allows?(:free_cast_from_exile?) || game.play_permissions.free_cast?(card, player))
      end

      def auto_pay_mana
        mana_cost.auto_pay(player: player)
        self
      end

      # Rule 702.51: tap an untapped creature you control to pay for {1} (`pay: :generic`)
      # or one mana of `pay` (one of the creature's own colors) toward this spell's cost.
      # Reduces the cost itself (`Costs::Mana#adjusted_by`, the same mechanism a static
      # cost-reduction ability uses) rather than paying from the mana pool, so this must
      # be called before any real mana payment (`pay_mana`/`auto_pay_mana`) -- paying
      # first and convoking after would reset the balance those payments already reduced,
      # since `adjusted_by` rebuilds `balance` from the (now smaller) cost.
      def convoke(creature, pay: :generic)
        raise "#{card.name} does not have convoke" unless card.convoke? || static_ability_allows?(:grants_convoke?)
        raise "#{creature.name} is tapped" if creature.tapped?
        raise "#{player.inspect} does not control #{creature.name}" unless creature.controller == player

        if pay == :generic
          raise "#{card.name}'s cost has no generic mana left to convoke" unless mana_cost.balance[:generic].to_i.positive?

          mana_cost.adjusted_by(generic: -1)
        else
          raise "#{creature.name} is not #{pay}" unless creature.colors.include?(pay)
          raise "#{card.name}'s cost has no #{pay} mana left to convoke" unless mana_cost.balance[pay].to_i.positive?

          mana_cost.adjusted_by(pay => -1)
        end

        creature.tap!
        self
      end

      # Rule 702.126: tap an untapped artifact you control to pay for {1} of this spell's cost. The spell needs improvise of
      # its own (`card.improvise?`) or from Archway of Innovation (`player.next_spell_improvise?`). Like #convoke it reduces
      # the cost itself, so call it before any mana payment.
      def improvise(artifact)
        raise "#{card.name} does not have improvise" unless card.improvise? || player.next_spell_improvise?
        raise "#{artifact.name} is not an artifact" unless artifact.artifact?
        raise "#{artifact.name} is tapped" if artifact.tapped?
        raise "#{player.inspect} does not control #{artifact.name}" unless artifact.controller == player
        raise "#{card.name}'s cost has no generic mana left to improvise" unless mana_cost.balance[:generic].to_i.positive?

        mana_cost.adjusted_by(generic: -1)
        artifact.tap!
        self
      end

      # Rule 702.180 (harmonize): tap an untapped creature you control to reduce the harmonize cost
      # by an amount of generic mana equal to its power (no more than the generic mana left).
      # Like #convoke it reduces the cost itself, so call it before any mana payment.
      def harmonize_tap(creature)
        raise "#{card.name} is not being cast with harmonize" unless harmonize?
        raise "#{creature.name} is tapped" if creature.tapped?
        raise "#{player.inspect} does not control #{creature.name}" unless creature.controller == player

        reduction = [creature.power, mana_cost.balance[:generic].to_i].min
        mana_cost.adjusted_by(generic: -reduction) if reduction.positive?
        creature.tap!
        self
      end

      # Rule 702.138 (escape): exile other cards from your graveyard as part of the escape cost. The card says which sets
      # of cards are acceptable with `escape_exile_valid?(cards)`. Cast with `cast_as(:escape, card:)` and call this
      # in the block.
      def escape_exile(cards)
        raise "#{card.name} is not being cast with escape" unless escape?

        cards = Array(cards)
        raise ArgumentError, "escape can't exile #{card.name} itself" if cards.include?(card)
        raise ArgumentError, "those cards aren't all in your graveyard" unless cards.all? { player.graveyard.cards.include?(_1) }
        raise ArgumentError, "those cards can't pay #{card.name}'s escape cost" unless card.escape_exile_valid?(cards)

        cards.each(&:exile!)
        @escape_exiled = true
        self
      end

      # Rule 702.119 (emerge): sacrifice a creature you control (the card's `emerge_from` type, creature by default)
      # to reduce the emerge cost (the card's `alternative_cost`) by its mana value. Like #convoke it reduces the
      # cost itself, so cast with `cast_as(:alternative, ...)` and call it before any mana payment. A static ability
      # answering `grants_emerge?(card, player)` (Herigast) grants emerge at the card's own mana cost: cast it normally.
      def emerge(creature)
        granted = static_ability_allows?(:grants_emerge?)
        raise "#{card.name} does not have emerge" unless granted || card.respond_to?(:emerge_from)
        raise "#{player.inspect} does not control #{creature.name}" unless creature.controller == player
        raise "#{creature.name} is not a valid emerge sacrifice" unless creature.type?(card.respond_to?(:emerge_from) ? card.emerge_from : "Creature")

        reduction = [creature.mana_value, mana_cost.balance[:generic].to_i].min
        mana_cost.adjusted_by(generic: -reduction) if reduction.positive?
        creature.sacrifice!
        self
      end

      # Rule 702.78 (conspire): as you cast it, tap two untapped creatures you control that share a
      # color with it; when you do, copy it. A card has conspire itself or is granted it by a
      # static ability that defines `grants_conspire?(card, player)` (Raiding Schemes).
      def conspire(first, second)
        unless card.respond_to?(:conspire?) && card.conspire? || static_ability_allows?(:grants_conspire?)
          raise "#{card.name} does not have conspire"
        end
        raise "conspire needs two different creatures" if first.equal?(second)

        [first, second].each do |creature|
          raise "#{creature.name} is tapped" if creature.tapped?
          raise "#{player.inspect} does not control #{creature.name}" unless creature.controller == player
          raise "#{creature.name} doesn't share a color with #{card.name}" if (creature.colors & card.colors).empty?
        end

        [first, second].each(&:tap!)
        @conspired = true
        self
      end

      # "You may cast this spell as though it had flash if you pay {2} more to cast it." (`Card.flash_extra_cost`):
      # raises the mana cost by that much and lets the spell be cast at instant speed. Call before paying the mana.
      def pay_for_flash
        raise "#{card.name} can't be cast with flash for an extra cost" unless card.flash_extra_cost
        return self if @paid_for_flash

        mana_cost.increase!(card.flash_extra_cost)
        @paid_for_flash = true
        self
      end

      # Rule 702.56 (replicate): pay the replicate cost +times+ times; when the spell is cast, it is copied that many
      # times (the copies may choose new targets). The energy is paid when the cast is finalized.
      def replicate(times = 1)
        if card.replicate_mana
          mana_cost.increase!(card.replicate_mana.transform_values { _1 * (times - (@replicated || 0)) })
          @replicated = times
          return self
        end

        raise "#{card.name} does not have replicate" unless card.replicate_energy
        raise "#{player.inspect} cannot pay for replicate #{times} time(s)" if player.energy < card.replicate_energy * times

        @replicated = times
        self
      end

      def pay_kicker(payment)
        kicker_cost.pay(player:, payment:)
        self
      end

      # A mana kicker (or entwine, modelled as one) paid with `pay_kicker` only records the payment; the mana leaves the
      # pool here, alongside the spell's own mana cost. Other kicker-like costs (Bargain, behold, gift) pay themselves.
      def finalize_kicker_mana!
        case kicker_cost
        when Costs::Kicker
          kicker_cost.finalize!(player) if !kicker_cost.zero? && kicker_cost.paid?
        when Costs::MultipleKickers
          kicker_cost.finalize!(player)
        end
      end

      # Offspring costs: the card's own, then any a static ability grants as it's cast
      # (Zinnia, Valley's Voice). Each is a separate additional cost, and each one
      # paid makes its own token copy.
      def offspring_costs
        @offspring_costs ||= begin
          granted = game.battlefield.static_abilities
            .of_type(Abilities::Static::GrantOffspring)
            .filter_map { |ability| ability.offspring_cost_for(card, player) }
          own = card.offspring_cost if card.respond_to?(:offspring_cost)
          [own, *granted].compact.map { |cost| Costs::Kicker.new(cost) }
        end
      end

      # Pays +cost+ (one of #offspring_costs: the card's own or a granted one), or the next
      # unpaid one in #offspring_costs order when none is given. Any subset can be paid.
      def pay_offspring(payment, cost = nil)
        # By identity: two equal grants (two Zinnias) are still separate costs.
        unpaid = offspring_costs.reject { |c| paid_offspring_costs.any? { |paid| paid.equal?(c) } }
        cost ||= unpaid.first
        raise "#{card.name} has no unpaid offspring cost" unless cost
        raise "#{card.name} offspring cost is not available" unless unpaid.any? { |c| c.equal?(cost) }

        cost.pay(player:, payment:)
        paid_offspring_costs << cost
        self
      end

      def paid_offspring_costs
        @paid_offspring_costs ||= []
      end

      # Additional costs a static ability attaches to casting this card (Dawnhand Dissident:
      # "...by removing three counters from among creatures you control in addition to paying
      # their other costs"). The ability answers `additional_cost_for(card, player)`.
      def granted_additional_costs
        game.battlefield.static_abilities
          .select { |ability| ability.respond_to?(:additional_cost_for) }
          .filter_map { |ability| ability.additional_cost_for(card, player) }
      end

      # "Remove N counters from among creatures you control" additional cost: `payment` is
      # an Array of `[creature, counter_class]` pairs.
      def pay_remove_counters(payment)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::RemoveCountersFromCreatures) }
        raise "Unknown additional remove-counters cost" unless cost

        cost.pay(player:, payment:)
        @paid_additional_costs << cost
        self
      end

      # "You may sacrifice any number of nonland permanents ... costs {1} less for each": sacrifices `permanents`
      # and reduces the generic part of the cost, so call it before paying mana.
      def pay_sacrifice_any(permanents)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::SacrificeAny) }
        raise "Unknown additional sacrifice cost" unless cost

        cost.pay(player:, payment: permanents)
        reduction = [cost.sacrificed.size, mana_cost.balance[:generic].to_i].min
        mana_cost.adjusted_by(generic: -reduction) if reduction.positive?
        @paid_additional_costs << cost
        self
      end

      def pay_sacrifice(target)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::Sacrifice) }
        raise "Unknown additional sacrifice cost" unless cost

        cost.pay(payment: target)
        @paid_additional_costs << cost
        self
      end

      # "Blight N or pay {M}" as an additional cost: `payment` is a creature (to blight)
      # or a mana payment hash (to pay the extra mana instead).
      def pay_blight_or_mana(payment)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::BlightOrMana) }
        raise "Unknown additional blight-or-mana cost" unless cost

        cost.pay(player:, payment: payment)
        @paid_additional_costs << cost
        self
      end

      # "Forage [or pay {M}]" as an additional cost: `payment` is three graveyard cards, a Food, or (for
      # "or pay") a mana payment hash.
      def pay_forage(payment)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::Forage) || additional_cost.is_a?(Costs::ForageOrMana) }
        raise "Unknown additional forage cost" unless cost

        cost.pay(player:, payment:)
        @paid_additional_costs << cost
        self
      end

      # Pays whichever additional cost is a `cost_class` through its own `pay(player:, payment:)`
      # (Stir Up Trouble's `Costs::SacrificeOrMana`).
      def pay_additional_cost(cost_class, payment)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(cost_class) }
        raise "Unknown additional #{cost_class} cost" unless cost

        cost.pay(player:, payment: payment)
        @paid_additional_costs << cost
        self
      end

      # "Behold a <type> [and exile it] [or pay {M}]" as an additional cost: `payment` is the
      # permanent or card to behold, or a mana payment hash for the "or pay" alternative.
      def pay_behold(payment)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::Behold) }
        raise "Unknown additional behold cost" unless cost

        cost.pay(player:, payment:)
        @paid_additional_costs << cost
        self
      end

      # "Blight X" as an additional cost: put X -1/-1 counters on `creature` (X up to the greatest
      # toughness among your creatures).
      def pay_blight_x(creature, x)
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::BlightX) }
        raise "Unknown additional blight-X cost" unless cost

        cost.pay(player:, payment: [creature, x])
        @paid_additional_costs << cost
        self
      end

      # "Pay N life" as an additional cost (Demonic Embrace from the graveyard): the life is lost as the spell is cast.
      def pay_additional_life
        cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::PayLife) }
        raise "Unknown additional life cost" unless cost
        raise "#{player.inspect} can't pay #{cost.amount} life" unless cost.can_pay?(player)

        @paid_additional_costs << cost
        self
      end

      def pay_discard(payment)
        if payment.is_a?(Array)
          cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::DiscardCards) }
          raise "Unknown additional discard cost" unless cost

          cost.pay(payment: payment)
        else
          cost = additional_costs.find { |additional_cost| additional_cost.is_a?(Costs::Discard) }
          raise "Unknown additional discard cost" unless cost

          cost.pay(player: player, payment: payment)
        end
        @paid_additional_costs << cost
        self
      end

      # A required target: keyword in the resolver is also a declaration
      # requirement, including cards without a single_target? annotation.
      def required_single_target?
        return false if card.respond_to?(:multi_target?) && card.multi_target?
        return false if card.respond_to?(:target_count_illegal_reason)
        card.respond_to?(:target_choices) && card.method(resolve_method).parameters.include?([:keyreq, :target])
      end

      def perform
        if modes.empty? && required_single_target? && targets.size != 1
          raise IllegalAction.new(self, "#{card.name} requires exactly one target")
        end
        validate_modes!

        # Additional costs with nothing to choose (Festival of Embers' 1 life) are paid on their own.
        (additional_costs - @paid_additional_costs).each do |cost|
          next unless cost.respond_to?(:auto_pay!)

          cost.auto_pay!(player)
          @paid_additional_costs << cost
        end
        missing_costs = additional_costs - @paid_additional_costs
        raise "Additional costs have not been paid" unless missing_costs.empty?

        # Casting a card you don't own (from an opponent's exile) makes you its controller.
        card.controller = player
        prepare_card

        # Settled before the life is paid: "once each turn" permissions stop applying afterwards.
        mana_cost
        if pays_life_instead?
          player.lose_life(life_payment)
          if @pay_life
            game.battlefield.static_abilities.each { _1.paid_life_for_spell!(card, player) if _1.respond_to?(:paid_life_for_spell!) }
          end
        end
        if pays_nothing_instead? && !commander_free_cast?
          game.battlefield.static_abilities.each { _1.paid_nothing_for_spell!(card, player) if _1.respond_to?(:paid_nothing_for_spell!) }
        end
        player.lose_life(@black_life * 2) if @black_life.to_i.positive?
        mana_cost.finalize!(player)
        @paid_additional_costs.each { |cost| cost.finalize!(player) if cost.is_a?(Costs::PayLife) }
        paid_offspring_costs.each { |cost| cost.finalize!(player) }
        finalize_kicker_mana!
        player.pay_energy!(card.replicate_energy * @replicated) if @replicated && card.replicate_energy
        gain_haste_on_resolve! if card.creature? && card.haste_mana_spent?
        player.consume_spell_cast!
        if card.zone&.graveyard?
          game.battlefield.static_abilities.each { _1.cast_from_graveyard!(card, player) if _1.respond_to?(:cast_from_graveyard!) }
        end
        origin_zone = card.zone
        game.stack.add(self)
        # Rule 601.2a: the card leaves the zone it was cast from and is on the stack until the spell resolves.
        origin_zone&.remove(card)
        game.stack_zone.add(card)
        card.cast_from_zone = origin_zone
        player.record_command_cast!(card) if origin_zone.equal?(game.command_zone)

        cast_event = Events::SpellCast.new(
          spell: card,
          player: player,
          from_zone: origin_zone,
          mana_cost: mana_cost,
          x_value: value_for_x,
          flashback: flashback?,
          # A modal spell's targets belong to its chosen modes, so ward and the like must read them from there too.
          targets: [*targets, *@modes.flat_map(&:targets)].uniq,
        )
        game.notify!(cast_event)
        announce_targets
        queue_cast_triggers(cast_event)

        queue_copy_triggers(cast_event)
      end

      # Every permanent this spell targets (including through its modes) became a target.
      def announce_targets
        all_targets = [*targets, *modes.flat_map { |mode| mode.respond_to?(:targets) ? mode.targets : [] }]
        all_targets.grep(Permanent).uniq.each do |target|
          game.notify!(Events::BecameTarget.new(permanent: target, controller: player, source: card))
        end
      end

      # "Whenever you cast an Elf spell, it gains haste until end of turn" (Tyvar Kell's emblem): the
      # permanent this spell resolves into gets haste.
      def gain_haste_on_resolve!
        @gains_haste = true
      end

      # Phyrexian mana and K'rrik's "for each {B} in a cost, you may pay 2 life rather than pay that mana": pays `count` of the
      # spell's {B} with 2 life each. Like #convoke it reduces the cost itself, so call it before any mana payment. Allowed when
      # the card has Phyrexian black symbols of its own (`phyrexian_black`) or a static ability answers `may_pay_life_for_black?`.
      def pay_life_for_black(count = 1)
        own = card.respond_to?(:phyrexian_black) ? card.phyrexian_black : 0
        raise "#{card.name} has no {B} to pay with life" unless count <= own || static_ability_allows?(:may_pay_life_for_black?)
        raise "#{card.name}'s cost has only #{mana_cost.balance[:black].to_i} {B} left" if mana_cost.balance[:black].to_i < count
        raise "#{player.inspect} cannot pay #{count * 2} life" if !count.positive? || player.life_total_frozen? || player.life < life_payment + (@black_life.to_i + count) * 2

        mana_cost.adjusted_by(black: -count)
        @black_life = @black_life.to_i + count
        self
      end

      # "Gain control of that spell" (Invert Polarity): the spell stays on the stack, now cast by `new_player`.
      def gain_control!(new_player)
        @player = new_player
        card.controller = new_player
      end

      def choose_mode(mode_class, &)
        raise InvalidModes, "#{mode_class} is not a mode of #{card.name}" unless card.modes.include?(mode_class)
        if card.respond_to?(:modes_budget)
          # "Choose up to five {P} worth of modes. You may choose the same mode more than once." (Seasons)
          spent = @modes.sum { |mode| mode.mode.points }
          raise InvalidModes, "#{card.name} allows #{card.modes_budget} worth of modes" if spent + mode_class.points > card.modes_budget
        else
          raise InvalidModes, "#{mode_class} was already chosen" if @modes.any? { |mode| mode.mode.instance_of?(mode_class) }
        end
        raise InvalidModes, "#{card.name} allows at most #{max_modes} modes" if max_modes && @modes.size >= max_modes

        mode_instance = mode_class.new(game: game, card: card)
        mode_instance.x_value = value_for_x.to_i if mode_instance.respond_to?(:x_value=)
        mode = Mode.new(mode_instance, source: card, controller: player)
        yield mode if block_given?
        @modes << mode
        # Escalate: pay the cost again for each mode beyond the first, so choose the modes before paying.
        mana_cost.increase!(card.escalate_cost) if @modes.size > 1 && card.respond_to?(:escalate_cost)
      end

      # Rule 700.2: the number of modes is fixed when the spell is cast. Only cards that declare
      # `choose_modes` are checked.
      def validate_modes!
        return unless card.respond_to?(:modes_to_choose)

        allowed = card.modes_to_choose
        return if allowed === @modes.size

        raise InvalidModes, "#{card.name} needs #{allowed} modes chosen, got #{@modes.size}"
      end

      # The mode classes that currently have something to target (or need no target).
      def available_modes
        card.modes.select { |mode_class| mode_targetable?(mode_class) }
      end

      def min_modes
        return 0 unless card.respond_to?(:modes_to_choose)

        allowed = card.modes_to_choose
        allowed.is_a?(Range) ? allowed.min : allowed
      end

      # Advisory, like #can_perform?: could enough modes be chosen right now?
      def modes_satisfiable?
        available_modes.size >= min_modes
      end

      def max_modes
        return unless card.respond_to?(:modes_to_choose)

        allowed = card.modes_to_choose
        allowed.is_a?(Range) ? allowed.max : allowed
      end

      def mode_targetable?(mode_class)
        mode = mode_class.new(game: game, card: card)
        return true unless mode.respond_to?(:target_choices)

        pools = mode.target_choices
        pools = [pools] unless mode.respond_to?(:multi_target?) && mode.multi_target?
        pools.all? { |pool| pool.any? }
      end

      # Gift (rule 702.174): as you cast the spell you may promise an opponent a gift. Only cards
      # with a gift can. Permanent spells give it through an enters trigger.
      def promise_gift(recipient: game.opponents(player).first)
        raise "#{card.name} has no gift" unless card.gift_kind

        raise ArgumentError, "Choose an opponent" unless game.opponents(player).include?(recipient)
        @gift_recipient = recipient
        @gift_promised = true
        card.gift_promised = true # so the card's target_choices can already depend on it
        self
      end

      def gift_promised? = !!@gift_promised

      def resolve!
        legal = legal_targets_at_resolution(card) { |target, index| can_target?(target, index) }
        mode_targets = modes.map(&:resolution_targets)
        if (targets.any? || modes.any? { _1.targets.any? }) && legal.none? && mode_targets.none?(&:any?) && !bestowed?
          return leave_stack_unresolved!
        end

        give_gift! if @gift_promised && (card.instant? || card.sorcery?)
        resolve_spell!(legal, mode_targets)
      ensure
        card.gift_promised = false if @gift_promised
      end

      class GiftTrigger < TriggeredAbility
        def initialize(permanent, cast)
          super(actor: permanent, event: nil)
          @cast = cast
        end

        def call = @cast.give_gift!
      end

      def give_gift!
        recipient = @gift_recipient
        return if recipient.lost?
        case card.gift_kind
        when :card then card.draw_card(player: recipient)
        when :food then card.create_token(token:Tokens::Food, controller: recipient)
        when :treasure then card.create_token(token:Tokens::Treasure, controller: recipient)
        when :tapped_fish then card.create_token(token:Tokens::Fish, controller: recipient, enters_tapped: true)
        end
        game.notify!(Events::GiftGiven.new(player: player, recipient: recipient))
      end

      # 707.10: preserve choices, not the mana payment or the card moves.
      def copy_options
        {
          value_for_x: value_for_x || (mana_cost.x && mana_cost.x / card.x_multiplier) || 0,
          kicked: kicker_cost.paid?, overloaded: overloaded?, distribution: copy_distribution,
        }
      end

      def resolve_spell!(legal, mode_targets)
        if modes.any?
          modes.zip(mode_targets).each { |mode, remaining| mode.resolve!(remaining) }
        else
          resolved = resolve_with_args(card,
            method: resolve_method,
            target: legal.first,
            targets: legal,
            kicked: kicker_cost.paid?,
            mana_spent: mana_cost.is_a?(Costs::Mana) ? mana_cost.mana_spent : {},
            evoked: evoked?,
            impending: impending?,
            bestowed: bestowed?,
            overloaded: overloaded?,
            flashback: flashback?,
            value_for_x: value_for_x || (mana_cost.x && mana_cost.x / card.x_multiplier) || card.x_blighted,
            controller: player,
            distribution: @distribution&.slice(*legal),
          )
        end

        resolved.grant_haste! if @gains_haste && resolved.is_a?(Permanent)

        after_resolving(resolved)

        card.x_blighted = nil
        # The card's own optional behold or gift cost outlives this cast: forget it was paid.
        kicker_cost.reset! if kicker_cost.is_a?(Costs::OptionalBehold) || kicker_cost.is_a?(Costs::OptionalBeholdChosenType) || kicker_cost.is_a?(Costs::Gift) || kicker_cost.is_a?(Costs::MultipleKickers)

        if resolved.is_a?(Permanent)
          if @gift_promised
            trigger = GiftTrigger.new(resolved, self)
            game.queue_triggers? ? game.queue_trigger!(trigger) : trigger.call
          end
          @paid_additional_costs.each { |cost| cost.resolved!(resolved) if cost.respond_to?(:resolved!) }
        end

        queue_offspring_triggers(resolved) if paid_offspring_costs.any?

        if game.stack.pending_choices? && (card.instant? || card.sorcery?)
          game.stack.defer_spell_exit!(self)
        else
          finish_resolution!
        end
      end

      def finish_resolution!
        move_after_resolving
      end

      private

      # DividedTargeting: the spell divides the amount.
      def divided_source = card

      # Conspire and replicate (rules 702.78, 702.56): "when you cast this spell, if its cost was paid, copy it" are
      # triggers on the stack above the spell; the copies appear when they resolve.
      def queue_copy_triggers(cast_event)
        abilities = []
        abilities << TriggeredAbility::Conspire.new(event: cast_event, actor: card) if @conspired
        abilities << TriggeredAbility::Replicate.new(event: cast_event, actor: card, copies: @replicated) if @replicated

        abilities.each { |ability| game.queue_triggers? ? game.queue_trigger!(ability) : ability.call }
      end

      # "When you cast this spell, ...": the card's own `cast_triggers` (it hears no event from hand or the stack).
      # Queued after the spell is on the stack, so they go on above it and resolve first. Casting an adventure half
      # casts the adventure, not the card's permanent face, so its cast triggers don't fire.
      def queue_cast_triggers(cast_event)
        return if adventure?

        doublers = game.battlefield.static_abilities
          .of_type(Abilities::Static::TriggeredAbilityDoubler)
          .select { _1.doubles_spell_trigger_for?(card, cast_event) }
        doublers.each { game.notify!(Events::TriggerDoubled.new(source: _1.source, permanent: card)) }

        trigger_classes = card.cast_triggers
        trigger_classes += [TriggeredAbility::Storm] if card.has_keyword?(Keywords::STORM) && !card.permanent?

        trigger_classes.each do |trigger_class|
          (1 + doublers.size).times do
            ability = trigger_class.new(actor: card, event: cast_event)
            next unless ability.trigger!

            game.queue_triggers? ? game.queue_trigger!(ability) : ability.call
          end
        end
      end

      # "If you do, when that creature enters, create a 1/1 token copy of it."
      def queue_offspring_triggers(resolved)
        return unless resolved.is_a?(Permanent) && resolved.zone&.battlefield?

        entered = game.current_turn.events.reverse.find do |event|
          event.is_a?(Events::EnteredTheBattlefield) && event.permanent == resolved
        end
        return unless entered

        paid_offspring_costs.size.times { resolved.perform_trigger!(Offspring::TokenCopyTrigger, entered) }
      end

      def castable_from_current_zone?
        if card.zone.equal?(game.command_zone)
          return game.commander? && player.commander_card?(card) && !casts_from_graveyard?
        end
        in_permitted_zone?(card, flashback: casts_from_graveyard?)
      end

      # --- Hooks the cost-mode subclasses override (see `Cast::Flashback` and friends) ---

      # The cost this cast starts from, before cost adjustments.
      def base_cost
        return static_alternative_cost if static_alternative_cost

        free_from_exile? || pays_life_instead? || pays_nothing_instead? ? Costs::Mana.new({}) : card.cost
      end

      # A Room is cast as one of its doors (`Cast::Door`).
      def casts_as_door? = false

      # Anything the card needs done to it as it is cast (a Room remembers which door).
      def prepare_card = nil

      # False for every mode that replaces the card's mana cost (so no paying life instead of it).
      def plain_cost? = true

      # Rule 118.6: a card with no mana cost is cast only for an alternative cost or "without paying its mana cost".
      def no_mana_cost_to_pay?
        card.no_mana_cost? && plain_cost? && !@mana_cost_replaced && !pays_nothing_instead? && !pays_life_instead? && !static_alternative_cost
      end

      def casts_from_graveyard? = false

      def exiles_after_resolving? = false

      def resolve_method = :resolve!

      def adventure_instant? = false

      # An adventure side with its own additional cost (Allure of Power) answers `adventure_additional_costs`.
      def printed_additional_costs
        card.respond_to?(:additional_costs) ? card.additional_costs : []
      end

      # Why this mode of casting is illegal for the card, or nil.
      def cost_mode_illegal_reason = nil

      def after_resolving(resolved) = nil

      def move_after_resolving
        return unless card.sorcery? || card.instant?

        if exiles_after_resolving?
          card.exile!
        elsif card.origin_zone&.graveyard? && game.emblems.any? { |emblem| emblem.owner == player && emblem.respond_to?(:exiles_after_graveyard_cast?) && emblem.exiles_after_graveyard_cast?(card) }
          card.exile!
        elsif card.exile_with_dream_counter
          card.exile_with_dream_counter = false
          card.exile!
          card.dream_counter = true
        elsif card.exile_with_time_counters
          counters = card.exile_with_time_counters
          card.exile!
          card.time_counters = counters
        elsif card.rebound? && card.origin_zone&.hand?
          card.exile!
        elsif card.exile_as_it_resolves?
          card.exile!
        elsif card.exile_instead_of_graveyard
          card.exile_instead_of_graveyard = false
          card.exile!
        elsif card.buyback? && kicker_cost.paid?
          card.move_to_hand!(card.owner)
          card.reset_kicker_cost!
        else
          card.move_to_graveyard!(card.owner)
        end
      end

      # Rule 405.2: once a spell is on the stack it isn't in any zone it could be cast
      # from again. `card.zone` doesn't track "on the stack" as its own state (it's still
      # whatever zone it was cast from until the spell resolves and moves it elsewhere),
      # so this is checked against the stack directly instead of folded into
      # `in_permitted_zone?`. Without this, asking twice whether the same still-unresolved
      # spell is castable says yes both times -- harmless for a caller that only ever
      # asks once, but a legality query built to be asked repeatedly (`Game#legal_actions`,
      # roadmap C2b) would offer it again and a caller that acted on that would re-pay its
      # cost against the same Costs::Mana object `card.cost`'s already at (a shallow `dup`
      # away from `Costs::Mana#auto_pay`/`#pay` mutating `@balance` in place), overpaying it.
      def already_on_stack?
        game.stack.spells.any? { |spell| spell.is_a?(Actions::Cast) && spell.card == card }
      end
    end
  end
end
