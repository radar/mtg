module Magic
  class Card
    include Types
    extend Forwardable
    def_delegators :@game, :logger, :battlefield, :exile, :current_turn

    include BattlefieldFilters
    include TurnHistory

    include Cards::Keywords

    include Cards::Shared::Events
    include Cards::Shared::Types
    attr_reader :game, :controller, :owner, :name, :cost, :kicker_cost, :types, :countered, :keyword_grants, :keywords, :protections, :delayed_responses, :modes
    attr_accessor :chosen_color
    # The other face of a double-faced card / the front face a back-face card belongs to.
    attr_accessor :front_face
    attr_accessor :tapped

    # Scratch values a spell remembers while it is cast and resolves (`Costs::Sacrifice` stores the creature it
    # sacrificed as `state[:last_sacrificed]`), as on a Permanent.
    def state = (@state ||= {})

    attr_reader :zone
    # True while this card sits in exile as an adventure, from where its owner may cast it later.
    attr_accessor :on_adventure
    # A dream counter (Goliath Daydreamer) on a card in exile; lost when it leaves exile.
    # `exile_with_dream_counter` marks a spell that will go to exile with one as it resolves.
    attr_accessor :dream_counter, :exile_with_dream_counter
    # A stash counter on a card in exile (Tinybones, Bauble Burglar); gone once the card leaves exile.
    attr_accessor :stash_counter
    # Gift: true while this spell resolves (or is a permanent entering) after its caster promised the gift.
    attr_writer :gift_promised
    # Suspend (and "exile it with three time counters on it"): the time counters on a card in exile, and how many a spell
    # puts on itself as it resolves. See `suspend` and `Actions::Suspend`.
    attr_accessor :time_counters, :exile_with_time_counters

    COST = {}
    GIFT = nil
    KICKER_COST = {}
    BACK_FACE = nil
    KEYWORDS = []
    PROTECTIONS = []
    MODES = []

    class << self
      def card_name(name)
        const_set(:NAME, name)
      end

      # A double-faced card: `back_face SomeBackFaceCard` on the front face's class.
      def back_face(card_class)
        const_set(:BACK_FACE, card_class)
      end

      # A back face has no mana cost, so its colours come from a colour indicator.
      def color_indicator(*colors)
        define_method(:colors) { colors }
      end

      def type(*types)
        const_set(:TYPE_LINE, types)
      end

      def cost(cost)
        const_set(:COST, cost)
      end

      def flashback(cost)
        define_method(:flashback_cost) do
          cost
        end
      end

      # "Flashback—{cost}, Behold three Elementals." (Kindle the Inner Flame): flashback is only legal while the
      # player controls or holds `count` cards of `type`. Beholding moves and taps nothing, so it is a requirement.
      def flashback_behold(count, type)
        define_method(:flashback_requirements_met?) do |player|
          player.creatures.count { _1.type?(type) } + player.hand.cards.count { _1.type?(type) } >= count
        end
      end

      # "Harmonize {cost}": castable from the graveyard for this cost (a Costs::Mana), exiled after.
      # `Actions::Cast::Harmonize.new(card:)`; `Cast#harmonize_tap` taps a creature to reduce it.
      def harmonize(cost)
        define_method(:harmonize_cost) do
          cost
        end
      end

      # "Escape—{cost}, Exile <count> other cards from your graveyard." (`Actions::Cast::Escape` reads these two methods).
      # `card_types:` instead of `exile:` is "Exile any number of other cards ... with N or more card types among them."
      def escape(cost, exile: nil, card_types: nil)
        define_method(:escape_cost) { cost }
        define_method(:escape_exile_valid?) do |cards|
          card_types ? Magic::CardTypes.among(cards).count >= card_types : cards.size == exile
        end
      end

      def rebound
        define_method(:rebound?) do
          true
        end
      end

      def blitz(cost)
        const_set(:BLITZ_COST, cost)
      end

      # "Suspend N--{cost}": from your hand, pay it to exile this card with N time counters (`player.suspend(card:)`). At the
      # beginning of its owner's upkeep a counter comes off; when the last does, its owner may cast it without paying its
      # mana cost. A card with `suspend` also handles the upkeep from exile (`Suspend::UpkeepTrigger`), through an included
      # module so a card that defines its own `event_handlers` (calling `super`) keeps it.
      def suspend(count, cost)
        define_method(:suspend_count) { count }
        define_method(:suspend_cost) { cost }
        include Suspend::EventHandlers
      end

      # "Ninjutsu {cost}": from your hand, pay it and return an unblocked attacker you control to hand to put this card
      # onto the battlefield tapped and attacking (`Actions::Ninjutsu`, `player.ninjutsu(card:, attacker:)`).
      def ninjutsu(cost)
        define_method(:ninjutsu_cost) { cost }
      end

      # "If this card is in your opening hand, you may begin the game with it on the battlefield" (Leylines):
      # `Game#start!` offers it to its owner once the opening hands are drawn.
      def begins_on_battlefield
        define_method(:begins_on_battlefield?) { true }
      end

      # "You may cast this spell as though it had flash if you pay {2} more to cast it." (Harbinger of the Tides):
      # `flash_extra_cost generic: 2`; cast with `Actions::Cast#pay_for_flash` (before paying the mana).
      def flash_extra_cost(**cost)
        define_method(:flash_extra_cost) { cost }
      end

      # "You may reveal this card from your opening hand. If you do, at the beginning of your first upkeep, ...": the card
      # defines `opening_hand_reveal_effect(game:, player:)`. See `Choice::RevealFromOpeningHand`.
      def reveals_from_opening_hand
        define_method(:reveals_from_opening_hand?) { true }
      end

      # "Impending N--{cost}": an alternative cost (`Actions::Cast::Impending`); the permanent enters with N time
      # counters and isn't a creature while it has any, losing one at the beginning of its controller's end step.
      #
      #   impending 4, Costs::Mana.new(generic: 2, white: 2)
      def impending(count, cost)
        define_method(:impending_count) { count }
        define_method(:impending_cost) { cost }
      end

      # "Bestow {cost}": an alternative cost (`Actions::Cast::Bestowed`) that makes the spell an Aura targeting a creature.
      # See `Cards::Bestowable`.
      #
      #   bestow Costs::Mana.new(generic: 1, blue: 1)
      def bestow(cost)
        include Cards::Bestowable
        define_method(:bestow_cost) { cost }
      end

      # "Bestow—{R}, Collect evidence 6": the bestow cost also collects evidence N (`Actions::Cast::Bestowed#collect_evidence`).
      def bestow_collect_evidence(amount)
        define_method(:bestow_collect_evidence) { amount }
      end

      # "You may cast ~ from your graveyard using its bestow ability."
      def bestow_from_graveyard
        define_method(:bestow_from_graveyard?) { true }
      end

      # "Spectacle {cost}": an alternative cost, castable only if an opponent lost life this turn
      # (`Actions::Cast::Spectacle`).
      #
      #   spectacle red: 1
      def spectacle(**cost)
        define_method(:spectacle_cost) { Costs::Mana.new(cost.dup) }
      end

      # "Evoke {cost}": an alternative cost; the permanent is sacrificed when it enters (cast with
      # `Actions::Cast::Evoked`, see `Permanent#evoked?`).
      def evoke(cost)
        const_set(:EVOKE_COST, cost)
      end

      # "Overload {cost}": cast with `player.cast_as(:overloaded, card:)`; `resolve!(overloaded:)` then affects each
      # object instead of a target (`Actions::Cast::Overloaded`).
      def overload(**cost)
        const_set(:OVERLOAD_COST, cost)
      end

      # "Replicate—Pay {E}{E}{E}": `replicate_energy 3`. Cast with `action.replicate(times)` to copy the spell that
      # many times (`Actions::Cast#replicate`).
      def replicate_energy(amount)
        const_set(:REPLICATE_ENERGY, amount)
      end

      # "Replicate {1}": `replicate_mana generic: 1`. Each time it is paid adds this to the spell's mana cost.
      def replicate_mana(**cost)
        const_set(:REPLICATE_MANA, cost)
      end

      # "Prototype {3}{R} — 2/2": `prototype cost: { generic: 3, red: 1 }, power: 2, toughness: 2`.
      def prototype(cost:, power:, toughness:)
        const_set(:PROTOTYPE, { cost: cost, power: power, toughness: toughness })
      end

      # "When this creature enters / Whenever it attacks, it connives." `connive :enters`, `connive :attacks` or
      # both: `connive :enters, :attacks`. Triggers are merged into any `etb_triggers` / `event_handlers` the
      # class defines itself.
      def connive(*whens)
        if whens.include?(:enters)
          define_method(:etb_triggers) { [*super(), TriggeredAbility::Connive] }
        end
        if whens.include?(:attacks)
          define_method(:event_handlers) do
            super().merge({ Events::FinalAttackersDeclared => TriggeredAbility::ConniveOnAttack }) { |_, a, b| Array(a) + Array(b) }
          end
        end
      end

      # "You may have this enter as a copy of a creature": Permanent.enter then holds off state-based
      # actions until the card's enters trigger clears `copy_choice_pending`.
      def enters_as_copy
        define_method(:enters_as_copy?) { true }
        define_method(:copy_exception_handlers) { {} }
      end

      def offspring(cost)
        const_set(:OFFSPRING_COST, cost)
      end

      def adventure(cost)
        const_set(:ADVENTURE_COST, cost)
      end

      def cycling(cost)
        const_set(:CYCLING_COST, cost)
      end

      # "Basic landcycling {1}{R}": cycling that searches for a basic land card instead of drawing.
      # `filter` names a `Filter[...]` (`:basic_lands`).
      def landcycling(cost, filter: :basic_lands)
        cycling(cost)
        const_set(:CYCLING_SEARCH, filter)
      end

      # "This spell can't be countered."
      def cant_be_countered
        define_method(:can_be_countered?) { false }
      end

      # A card with no mana cost (rule 118.6 / 202.1b) can't be cast by paying it: only an alternative cost or an effect
      # that casts it "without paying its mana cost" (suspend) can. `Actions::Cast#illegal_reason` checks it.
      def no_mana_cost
        define_method(:no_mana_cost?) { true }
      end

      def buyback
        define_method(:buyback?) do
          true
        end
      end

      # "Convoke (Your creatures can help cast this spell. Each creature you tap while
      # casting this spell pays for {1} or one mana of that creature's color.)"
      def convoke
        define_method(:convoke?) do
          true
        end
      end

      def kicker_cost(cost)
        const_set(:KICKER_COST, cost)
      end

      # "Kicker {G} and/or {1}{U}": each cost is payable on its own; `kicker_cost` is a `Costs::MultipleKickers`.
      def multiple_kickers(*costs)
        define_method(:kicker_cost) { @multiple_kickers ||= Costs::MultipleKickers.new(*costs) }
      end

      # "Entwine {2}": a kicker whose payment lets the caster choose every mode (see `choose_modes`).
      def entwine(cost)
        kicker_cost(cost)
        define_method(:entwined?) { true }
      end

      # "Escalate {G}": pay the cost again for each mode chosen beyond the first (`Actions::Cast#choose_mode`).
      def escalate(cost)
        define_method(:escalate_cost) { cost }
      end

      # "Gift a card" / "Gift a Food" / "Gift a tapped Fish" (:card, :food, :tapped_fish): as you cast
      # it, you may promise an opponent a gift (`Actions::Cast#promise_gift`). It's given as the spell
      # resolves; the card's effects then check `gift_promised?`.
      def gift(kind)
        const_set(:GIFT, kind)
      end

      def power(power)
        const_set(:POWER, power)
      end

      def toughness(power)
        const_set(:TOUGHNESS, power)
      end

      def keywords(*keywords)
        const_set(:KEYWORDS, Keywords.list(*keywords))

        include Cards::KeywordHandlers::Prowess if keywords.include?(:prowess)
        include Cards::KeywordHandlers::Annihilator if keywords.any?(Cards::Keywords::Annihilator)
      end

      def protections(*protections)
        const_set(:PROTECTIONS, *protections)
      end

      def modes(*modes)
        const_set(:MODES, modes)
      end

      # "Choose two —": how many modes the caster must pick (an Integer, or a Range for "one or more"). Unset = not enforced.
      # `all_if_paid`: "If ~'s additional cost was paid, choose both instead." (Pyrrhic Strike) -- every mode when the
      # card's `kicker_cost` is paid, as with entwine.
      def choose_modes(count, all_if_paid: false)
        define_method(:modes_to_choose) do
          (all_if_paid || respond_to?(:entwined?)) && kicker_cost.paid? ? self.class::MODES.size : count
        end
      end

      # "Choose up to five {P} worth of modes. You may choose the same mode more than once." (Seasons): each Mode
      # declares its `points`, and `Actions::Cast#choose_mode` allows repeats until the budget is spent.
      def modes_budget(points)
        define_method(:modes_budget) { points }
      end

      def enters_the_battlefield(&block)
        etb = Class.new(TriggeredAbility::EnterTheBattlefield)
        etb.define_method(:call, &block)
        # Named, so a game holding a Permanent that uses this trigger can be Marshal-dumped.
        const_set(:GeneratedEnterTheBattlefieldTrigger, etb)

        define_method(:etb_triggers) do
          [etb]
        end
      end

      # "When this enters, <effect with a target>": the block returns the `Choice::Targeted` that performs the effect.
      # Its target is announced as the trigger goes on the stack (603.3d), not when it resolves.
      def enters_the_battlefield_targeting(&block)
        etb = Class.new(TriggeredAbility::EnterTheBattlefield)
        etb.define_method(:target_choice, &block)
        const_set(:GeneratedEnterTheBattlefieldTrigger, etb)

        define_method(:etb_triggers) do
          [etb]
        end
      end

      def enters_tapped
        define_method(:enters_tapped?) do
          true
        end
      end

      # "~ enters with two +1/+1 counters on it."
      # "~ enters with a divinity counter on it if you cast it from your hand." (`if_cast_from_hand: true`:
      # Permanent.enter adds it only for a spell cast from the hand.)
      # "~ enters with eight revival counters on it if you cast it." (`if_cast: true`, Nine-Lives Familiar: cast from
      # anywhere.)
      def enters_with_counters(counter_type, amount, if_cast_from_hand: false, if_cast: false)
        method = if if_cast then :entering_counters_if_cast
                 elsif if_cast_from_hand then :entering_counters_if_cast_from_hand
                 else :entering_counters
                 end
        define_method(method) { { counter_type => amount } }
      end

      def additional_lands_per_turn(amount)
        define_method(:additional_lands_per_turn) do
          amount
        end
      end

      # "Whenever this becomes the target of a spell or ability an opponent controls, counter it
      # unless that player pays the ward cost." One trigger for spells, one for abilities.
      # `discard: true` is "Ward--Discard a card"; `sacrifice: "Food"` is "Ward--Sacrifice a Food";
      # `sacrifice_nonland: 3` is "Ward--Sacrifice three nonland permanents".
      # `sacrifice_any: 2` is "Ward--Sacrifice two permanents".
      def ward(life: nil, generic: nil, discard: false, sacrifice: nil, sacrifice_nonland: nil, sacrifice_any: nil)
        ward_call = lambda do |trigger, spell: nil, ability: nil|
          trigger.game.choices.add(
            Choice::Ward.new(actor: trigger.actor, payer: trigger.event.player, spell: spell, ability: ability, generic: generic, life: life, discard: discard, sacrifice: sacrifice, sacrifice_nonland: sacrifice_nonland, sacrifice_any: sacrifice_any)
          )
        end

        spell_trigger = Class.new(TriggeredAbility::SpellCast) do
          define_method(:should_perform?) { opponents.include?(event.player) && event.targets.include?(actor) && !actor.ward_suppressed? }
          define_method(:call) { ward_call.call(self, spell: event.spell) }
        end
        ability_trigger = Class.new(TriggeredAbility) do
          define_method(:should_perform?) { opponents.include?(event.player) && event.targets.include?(actor) && !actor.ward_suppressed? }
          define_method(:call) { ward_call.call(self, ability: event.ability) }
        end
        const_set(:WARD_TRIGGER, spell_trigger)
        const_set(:WARD_ABILITY_TRIGGER, ability_trigger)
      end
    end

    # Class-level Game.start! can receive libraries built before the game exists.
    def join_game(game)
      return if @game.equal?(game)

      @game.zone_replacement_cards.delete(self)
      @game = game
      game.zone_replacement_cards << self if zone_replacement_effects.any?
      @back_face&.join_game(game)
    end

    def initialize(game: Game.new, owner:)
      @countered = false
      @revealed = false
      @name = self.class::NAME
      @types = self.class::TYPE_LINE
      @game = game
      @cost = Costs::Mana.new(self.class::COST.dup)
      @kicker_cost = Costs::Kicker.new(self.class::KICKER_COST.dup)
      @tapped = tapped
      @delayed_responses = []
      @keywords = self.class::KEYWORDS
      @keyword_grants = []
      @protections = self.class::PROTECTIONS
      @modes = self.class::MODES
      @controller = @owner = owner
      game.zone_replacement_cards << self if zone_replacement_effects.any?
    end

    def inspect
      "#<Card name:#{name}>"
    end

    def to_s
      name
    end

    # A back face has the mana value of its front face (rule 711.4c).
    def mana_value
      return front_face.mana_value if front_face

      prototyped ? prototype_cost.mana_value : cost.mana_value
    end
    alias_method :cmc, :mana_value
    alias_method :converted_mana_cost, :mana_value

    attr_accessor :commander_color

    def colors
      return [commander_color] if commander_color
      return [] if devoid?

      prototyped ? prototype_cost.colors : cost.colors
    end

    # Rule 718: set while a prototyped card is a spell or permanent; it then has the prototype's cost, colour and
    # power/toughness. Reset when the card leaves the stack and battlefield (`#zone=`).
    attr_accessor :prototyped

    def prototype_cost
      self.class.const_defined?(:PROTOTYPE, false) ? Costs::Mana.new(self.class::PROTOTYPE[:cost].dup) : nil
    end

    def back_face
      return unless (face_class = self.class::BACK_FACE)

      @back_face ||= face_class.new(game:, owner:).tap { _1.front_face = self }
    end

    def double_faced? = !self.class::BACK_FACE.nil?

    # "This spell costs {1} less to cast for each ..." -- a change for `Costs::Mana#adjusted_by`
    # (values may be callables), applied by `Actions::Cast` while this card is being cast.
    # Static abilities on the battlefield can't do this: the card is in hand.
    def self_mana_cost_adjustment = nil

    def color_identity
      cost.colors | [commander_color].compact
    end

    def multi_colored?
      colors.count > 1
    end

    def colorless?
      colors.count == 0
    end

    def can_be_countered?
      !game.battlefield.static_abilities.any? { |ability| ability.respond_to?(:prevents_countering?) && ability.prevents_countering?(self) }
    end

    def gift_kind = self.class::GIFT

    def gift_promised? = !!@gift_promised

    def return_to_hand
      move_to_hand!
    end

    def move_to_hand!(target_controller = controller)
      move_zone!(to: target_controller.hand)
    end

    def move_to_graveyard!(target_controller = controller)
      move_zone!(to: target_controller.graveyard)
    end

    # Keywords a spell has only while it's on the stack ("those spells gain wither").
    def gain_keyword_as_spell!(keyword)
      (@spell_keywords ||= []) << keyword
    end

    def keywords
      @spell_keywords ? [*@keywords, *@spell_keywords] : @keywords
    end

    # The zone the card was cast from, while it is on the stack (`zone` is the stack then; see Zones::Stack).
    attr_accessor :cast_from_zone

    # Whether this card was cast with escape and is still on the stack or battlefield ("unless it escaped").
    attr_writer :escaped

    def escaped? = @escaped || false

    # The zone a spell was cast from, or the zone the card is in when it is not on the stack.
    def origin_zone = zone&.stack? ? cast_from_zone : zone

    attr_reader :zone_version

    def zone=(zone)
      @zone_version = @zone_version.to_i + 1 unless @zone.equal?(zone)
      # Casting only moves the card onto the stack: what the cast set up (controller, keywords, counters) stays.
      return @zone = zone if zone&.stack?

      @cast_from_zone = nil
      @prototyped = false unless zone&.battlefield?
      @escaped = false unless zone&.battlefield?
      @spell_keywords = nil
      @on_adventure = false unless zone&.exile?
      @dream_counter = false unless zone&.exile?
      @stash_counter = false unless zone&.exile?
      @exile_with_dream_counter = false
      @time_counters = nil unless zone&.exile?
      @exile_with_time_counters = nil
      # Only a spell (or a permanent's card) can be controlled by someone other than its owner.
      @controller = owner unless zone&.battlefield?
      @zone = zone
    end

    # Set as the card is cast (Actions::Cast#perform), for a player casting a card they don't own.
    attr_writer :controller

    # 707.10. Choices may retain this object beyond the resolution call.
    # Keep the original spell's controller and zone untouched.
    def spell_copy_for(player)
      dup.tap do |copy|
        copy.instance_variable_set(:@owner, player)
        copy.instance_variable_set(:@state, @state.dup) if @state
        copy.controller = player
      end
    end

    def move_zone!(to:)
      @revealed = false
      effect = Effects::MoveCardZone.new(
        from: zone,
        to: to,
        target: self,
        source: self,
      )

      game.add_effect(effect)
    end

    def hand
      controller.hand
    end

    # Puts the card onto the battlefield without casting it (back from exile, say), under its owner's control. An Aura
    # needs something to enchant, so its owner is asked (see Choice::AttachReturningAura); with nothing legal it stays put.
    def return_to_battlefield!
      return resolve! unless is_a?(Cards::Aura)

      choice = Choice::AttachReturningAura.new(actor: self)
      game.add_choice(choice) if choice.choices.any?
    end

    def resolve!(enters_tapped: enters_tapped?, kicked: false, attach_to: nil, controller: owner, mana_spent: {}, evoked: false, value_for_x: nil, impending: false)
      if permanent?
        permanent = Magic::Permanent.resolve_spell(
          game: game,
          owner: owner,
          controller: controller,
          card: self,
          from_zone: zone,
          enters_tapped: enters_tapped,
          kicked: kicked,
          attach_to: attach_to,
          mana_spent: mana_spent,
          evoked: evoked,
          value_for_x: value_for_x,
          impending: impending,
        )
        # A card resolving from the stack has no zone, so Permanent.resolve_spell can't move it.
        move_zone!(to: battlefield) unless zone&.battlefield?
        permanent
      end
    end

    alias_method :play!, :resolve!

    # Plays a modal double-faced card as its back face (a land): it enters with the back face up, tapped if that
    # face says so. A separate method because a spell front's `resolve!` is its spell effect.
    def play_back_face!(controller: owner, enters_tapped: back_face.enters_tapped?)
      permanent = Magic::Permanent.resolve_spell(game:, owner:, controller:, card: self, from_zone: zone, enters_tapped:, transformed: true)
      move_zone!(to: battlefield) unless zone&.battlefield?
      permanent
    end

    # "If a spell or ability an opponent controls causes you to discard ~, put it onto the battlefield instead of
    # putting it into your graveyard." (Wilt-Leaf Liege; the card defines `enters_when_discarded_by_opponent?`).
    # `by` is the player controlling the spell or ability that made its owner discard it. True if it entered.
    def discarded_by_opponent!(by)
      return false unless by && by != owner && respond_to?(:enters_when_discarded_by_opponent?) && enters_when_discarded_by_opponent?

      Permanent.put_onto_battlefield(game:, card: self, owner:, from_zone: zone)
      true
    end

    # A discarded card with madness (`madness_cost`) is exiled and its owner may cast it for that cost
    # (`Choice::Madness`).
    #
    # Every discard notifies `Events::CardDiscarded` ("Whenever an opponent discards a card", Tinybones).
    def discard!(by: nil)
      player = zone&.owner || owner
      if discarded_by_opponent!(by)
        result = nil
      elsif respond_to?(:madness_cost) && zone&.hand?
        move_zone!(to: exile)
        game.choices.add(Choice::Madness.new(actor: self, card: self))
      else
        result = move_zone!(to: zone.owner.graveyard)
      end
      game.notify!(Events::CardDiscarded.new(card: self, player:))
      result
    end

    def exile!
      move_zone!(to: exile)
    end

    def notify!(event)
      game.current_turn.notify!(event)
    end

    def reveal!(notify: true)
      game&.payment_transaction&.irreversible! if zone&.library?
      @revealed = true
      game&.notify!(Events::CardsRevealed.new(player: controller, cards: [self])) if notify
      self
    end

    def conceal!
      @revealed = false
      self
    end

    def revealed?
      !!@revealed
    end

    def enters_tapped?
      false
    end

    # "As this land enters, you may pay N life. If you don't, it enters tapped." (a shock land, or a spell // land back
    # face): N, or nil for a land that does not offer it.
    def shock_life
      nil
    end

    # Counters the permanent enters with ({ "+1/+1" => 2 }).
    def entering_counters
      {}
    end

    # Counters granted for this turn only to the next permanent this card becomes ("If you cast a spell this
    # way, that creature enters with a finality counter on it": Osteomancer Adept).
    def enter_with_counters_this_turn!(counters)
      @extra_entering = [game.current_turn.number, counters]
    end

    def extra_entering_counters
      turn, counters = @extra_entering
      turn == game.current_turn.number ? counters : {}
    end

    # Counters it enters with because of the X it was cast with (Jacked Rabbit: X +1/+1 counters).
    def entering_counters_for_x(_x)
      {}
    end

    # Counters it enters with only when cast from the hand (Myojin of Night's Reach).
    def entering_counters_if_cast_from_hand
      {}
    end

    # Counters it enters with only when cast, from any zone (Nine-Lives Familiar).
    def entering_counters_if_cast
      {}
    end

    # Counters it enters with only when cast from the graveyard (Undead Sprinter).
    def entering_counters_if_cast_from_graveyard
      {}
    end

    def activated_abilities
      []
    end

    def begins_on_battlefield? = false
    def flash_extra_cost = nil
    def reveals_from_opening_hand? = false

    # "You can't cast this unless ..." (Rakdos, Lord of Riots): why +player+ can't cast this card right now, or nil.
    # `by_effect` casts skip it.
    def cast_prohibited_reason(_player) = nil

    # In exile with time counters, waiting to be cast (suspend).
    def suspended? = !!zone&.exile? && time_counters.to_i.positive?

    # How many times X appears in the mana cost: 2 for {X}{X}. The mana to pay is X times this.
    def x_multiplier = [self.class::COST[:x].to_i, 1].max

    # Harmonize granted by an effect until end of turn, its cost being the card's mana cost
    # (Songcrafter Mage). A card with its own `harmonize` macro overrides `harmonize_cost`.
    def grant_harmonize_until_end_of_turn!
      @harmonize_granted_turn = game.current_turn.number
    end

    # Flashback granted by an effect until end of turn, its cost being the card's mana cost
    # (Sphinx of Forgotten Lore). A card with its own `flashback` macro uses that cost instead.
    def grant_flashback_until_end_of_turn!
      @flashback_granted_turn = game.current_turn.number
    end

    # The flashback cost this card has right now (its own, or a granted one), or nil.
    def flashback_cost_now
      return flashback_cost if respond_to?(:flashback_cost)

      cost if @flashback_granted_turn && @flashback_granted_turn == game.current_turn.number
    end

    # The cost to cast this card from the graveyard with harmonize, or nil when it has none now.
    def harmonize_cost
      cost if @harmonize_granted_turn && @harmonize_granted_turn == game.current_turn.number
    end

    # Abilities a card activates from its owner's graveyard (Renew, "Exile this card from your
    # graveyard: ..."), as instances: `[GraveyardAbility.new(source: self)]`.
    def graveyard_abilities
      []
    end

    # Abilities a card activates from its owner's hand (Channel, "{1}{G}, Discard this card: ..."), as instances:
    # `[ChannelAbility.new(source: self)]`.
    def hand_abilities
      []
    end

    def etb_triggers
      []
    end

    def ltb_triggers
     []
    end

    # "When you cast this spell, ...": `TriggeredAbility::CastThisSpell` subclasses, queued by `Actions::Cast#perform`.
    def cast_triggers
      []
    end

    def death_triggers
      []
    end

    def static_abilities
      []
    end

    # Rule 702.73a: changeling is a characteristic-defining ability, so a card with the keyword is
    # every creature type in every zone, not just on the battlefield. (Abilities::Static::Changeling
    # does the same for a source that is all creature types without the keyword.)
    def types
      base = changeling? || static_abilities.include?(Abilities::Static::Changeling) ? (@types + Types::Creatures.values).uniq : @types

      extra = types_granted_outside_battlefield
      extra.empty? ? base : (base + extra).uniq
    end

    # "Creature spells you control and creature cards you own that aren't on the battlefield are the chosen type in addition
    # to their other types" (Leyline of Transformation): battlefield static abilities answering
    # `outside_battlefield_type_grants(card)`. A permanent's own types are worked out by ContinuousEffects instead.
    def types_granted_outside_battlefield
      return [] unless @types.include?(Types::Creature) && game && !zone&.battlefield?

      game.battlefield.static_abilities.flat_map do |ability|
        ability.respond_to?(:outside_battlefield_type_grants) ? ability.outside_battlefield_type_grants(self) : []
      end
    end

    def graveyard_static_abilities
      []
    end

    def replacement_effects
      {}
    end

    # Replacement effects the card applies to itself while in a zone other than the battlefield (hand,
    # library, graveyard, exile, the stack): "If ~ would be put into a graveyard from anywhere, ... instead"
    # (Darksteel Colossus). Same shape as #replacement_effects; the receiver is the Card.
    def zone_replacement_effects
      {}
    end

    def replacement_effect_for(context) = replacement_effects_for(context).first

    def replacement_effects_for(context)
      zone_replacement_effects.filter_map do |matcher, replacement_effect|
        next unless matcher.nil? || context.effect.is_a?(matcher)
        next if context.applied_replacement_keys.include?([object_id, replacement_effect])

        replacement = replacement_effect.new(receiver: self)
        replacement if replacement.applies_with_context?(context)
      end
    end

    def state_triggered_abilities
      []
    end

    def additional_lands_per_turn
      0
    end

    def token?
      false
    end

    def all_creature_types?
      changeling?
    end

    def rebound?
      false
    end

    def enters_as_copy? = false

    # Event handlers this card keeps while a permanent is a copy of something else: the "except it has ..." part of a
    # copy effect. A card that enters as a copy keeps none unless it overrides this (Copycrook's connive).
    def copy_exception_handlers = event_handlers

    # "If that spell would be put into your graveyard, exile it instead" for one cast (`exile_once!`), or
    # always for a card that overrides this (Morningtide's Light).
    def exile_once! = @exile_once = true

    def exile_as_it_resolves?
      once = @exile_once
      @exile_once = false
      !!once
    end
    # X paid for a "blight X" additional cost (Costs::BlightX).
    attr_accessor :x_blighted
    # True once mana from a Treasure was spent to cast this card (set by ManaRestriction::FromTreasure, reset when the
    # cost is paid). Read by "if mana from a Treasure was spent to cast it".
    attr_accessor :treasure_mana_spent
    def treasure_mana_spent? = !!treasure_mana_spent
    # True once mana carrying ManaRestriction::HasteForCreatureSpell was spent to cast this creature card (reset when the
    # cost is paid). Actions::Cast reads it to give the spell haste.
    attr_accessor :haste_mana_spent
    def haste_mana_spent? = !!haste_mana_spent
    # Set on an instant or sorcery cast by an effect that says "if that spell would be put into your graveyard, exile
    # it instead" (Bilbo, Thief in the Night). Actions::Cast exiles the card as it resolves or is countered, then clears it.
    attr_accessor :exile_instead_of_graveyard

    def evoke_cost
      self.class.const_defined?(:EVOKE_COST, false) ? Costs::Mana.new(self.class::EVOKE_COST.dup) : nil
    end

    # Energy paid per replicate (nil when the card has no replicate).
    def replicate_energy
      self.class.const_defined?(:REPLICATE_ENERGY, false) ? self.class::REPLICATE_ENERGY : nil
    end

    # Mana paid per replicate (nil when the replicate cost is not mana).
    def replicate_mana
      self.class.const_defined?(:REPLICATE_MANA, false) ? self.class::REPLICATE_MANA : nil
    end

    def overload_cost
      self.class.const_defined?(:OVERLOAD_COST, false) ? Costs::Mana.new(self.class::OVERLOAD_COST.dup) : nil
    end

    def blitz_cost
      self.class.const_defined?(:BLITZ_COST, false) ? Costs::Mana.new(self.class::BLITZ_COST.dup) : nil
    end

    # The card's own offspring cost as a raw cost (Actions::Cast wraps it), or nil.
    def offspring_cost
      self.class.const_defined?(:OFFSPRING_COST, false) ? self.class::OFFSPRING_COST.dup : nil
    end

    def adventure_cost
      self.class.const_defined?(:ADVENTURE_COST, false) ? Costs::Mana.new(self.class::ADVENTURE_COST.dup) : nil
    end

    def cycling_cost
      self.class.const_defined?(:CYCLING_COST, false) ? Costs::Mana.new(self.class::CYCLING_COST.dup) : nil
    end

    # The `Filter[...]` name a landcycling card searches for, or nil for plain cycling.
    def cycling_search
      self.class.const_defined?(:CYCLING_SEARCH, false) ? self.class::CYCLING_SEARCH : nil
    end

    def cycling?
      !!cycling_cost
    end

    # What cycling does once the card is discarded: draw a card, or search for a land (landcycling). A card whose
    # discard-from-hand ability does something else (Waker of Waves) overrides it.
    def cycling_effect!
      if cycling_search
        game.search_library(self, find: cycling_search, to: :hand, reveal: true)
      else
        draw_card
      end
    end

    # "You may cast this card from your graveyard" (Demonic Embrace): castable from its owner's graveyard, with whatever
    # additional costs the card asks for (`additional_costs`).
    def may_cast_from_graveyard? = false

    def buyback?
      false
    end

    # Forgets that the kicker (or buyback) cost was paid: the next cast starts unpaid. `Costs::Kicker#paid?` reads its
    # balance, which stays zero once paid, so a buyback spell back in hand would otherwise count as bought back again.
    def reset_kicker_cost!
      @kicker_cost = Costs::Kicker.new(self.class::KICKER_COST.dup)
    end

    # A nonland card printed with no mana cost (Ancestral Vision, Lotus Bloom): see `Card.no_mana_cost`.
    def no_mana_cost? = false

    def convoke?
      false
    end

    def improvise?
      false
    end

    # "Hexproof from activated and triggered abilities" (Volatile Stormdrake): opponents' abilities can't target it.
    def hexproof_from_abilities?
      keywords.any? { _1.is_a?(Keywords::HexproofFromAbilities) }
    end

    def prowess_trigger
      -> (permanent, event) do
        Cards::KeywordHandlers::Prowess.trigger(permanent: permanent, event: event)
      end
    end

    def choose_mode(mode)
      mode.new(source: self)
    end

    def can_attack? = !defender?
    def can_block?(_) = true
    def can_be_blocked?(_) = true
    # "Can't be blocked by more than one creature": the most creatures that may block it (nil: no limit).
    def maximum_blockers = nil
    # "This creature must be blocked if able."
    def must_be_blocked? = false
    # "This creature attacks each combat if able."
    def must_attack? = false
    # "Can't attack alone" / "can't block alone" (Toby's Beast): illegal unless another creature attacks/blocks too.
    def cant_attack_alone? = false
    def cant_block_alone? = false
    # An Aura that goads the creature it enchants (Ghoulish Impetus).
    def goads_enchanted? = false
    # An Aura that makes the creature it enchants attack each combat if able (Furor of the Bitten).
    def forces_enchanted_to_attack? = false
    # How many attackers this creature can block at once; override for "can block an additional creature".
    def maximum_attackers_blocked = 1
    def can_activate_ability?(_) = true
    # "You have no maximum hand size."
    def no_maximum_hand_size? = false
    # "Your maximum hand size is five." (a number replacing seven, or nil)
    def fixed_maximum_hand_size = nil
    # "Skip your draw step."
    def skips_draw_step? = false
    # "You don't lose the game for having 0 or less life." (Marina Vendrell's Grimoire)
    def prevents_losing_at_zero_life? = false
    # "Each opponent's maximum hand size is reduced by N." (Locust Miser)
    def opponents_maximum_hand_size_reduction = 0

    def add_choice(choice, **args)
      case choice
      when :discard
        game.add_choice(Magic::Choice::Discard.new(player: controller, **args))
      when :scry
        game.add_choice(Magic::Choice::Scry.new(**args))
      else
        raise "Unknown choice: #{choice.inspect}"
      end
    end

    def opponents
      game.opponents(controller)
    end

    def receive_event(event)
      handler_class = event_handlers[event.class]
      # On the battlefield the Permanent dispatches event handlers itself (with itself as the actor); a card that
      # is still subscribed from an earlier zone must not handle the event a second time, as a bare card.
      return if zone&.battlefield?
      return if zone&.graveyard? && !handler_class.respond_to?(:works_from_graveyard?)
      if zone.is_a?(Zones::Command)
        return unless handler_class.respond_to?(:works_from_command_zone?) && handler_class.works_from_command_zone?
      end
      # Likewise, an exiled card only handles events its handler says work from exile.
      return if zone&.exile? && !handler_class.respond_to?(:works_from_exile?)

      if handler_class
        logger.debug "EVENT HANDLER: #{self} handling #{event}"
        handler = handler_class.new(actor: self, event: event)

        handler.perform!
      end
    end
  end
end
