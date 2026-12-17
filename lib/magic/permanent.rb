module Magic
  class Permanent
    include Permanents::Creature
    include Permanents::Planeswalker
    include Permanents::Enchantment
    include Permanents::Modifications
    include Keywords
    include Types
    include Targetable
    include EffectShortcuts

    extend Forwardable
    attr_reader :game,
      :owner,
      :controller,
      :card,
      :types,
      :power,
      :toughness,
      :keywords,
      :attachments,
      :protections,
      :modifiers,
      :keyword_grants,
      :counters,
      :state_triggered_abilities,
      :exiled_cards,
      :cannot_untap_next_turn,
      :timestamp

    # The card exiled to pay a "behold ... and exile it" cost, returned when this leaves (Costs::Behold).
    attr_accessor :beheld_card

    attr_accessor :copied_card, :chosen_creature_type, :chosen_card_name, :exile_cast_permission_turn, :ring_bearer, :prevent_opponent_lifegain_turn, :pending_mana_ability_uses

    # Set by ContinuousEffects from Abilities::Static::CharacteristicSetting.
    attr_accessor :text_changes

    def printed_word(word)
      return word unless text_changes

      text_changes.reduce(word) { |value, (from, to)| from.eql?(value) ? to : value }
    end

    attr_accessor :color_override, :name_override, :lost_all_abilities_by_effect

    # Set for a token copy that "has no mana cost" (Eternalize, Embalm): its mana value is 0 whatever it copies.
    attr_writer :mana_cost_removed

    def_delegators :@card, :name, :colors, :colorless?, :opponents, :type_grants
    def_delegators :@game, :logger

    # What this permanent adds to the creature it's attached to. Each hone counter on an Equipment grants +1/+0.
    def power_modification = @card.power_modification + counters.of_type(Counters::Hone).count + counter_scaled_modification

    def toughness_modification = @card.toughness_modification + counter_scaled_modification

    # "Enchanted creature gets +1/+1 for each +1/+1 counter on this Aura": a card answering `enchanted_bonus_per_plus_one_counter`
    # gives that much per +1/+1 counter on this permanent.
    def counter_scaled_modification
      return 0 unless @card.respond_to?(:enchanted_bonus_per_plus_one_counter)

      @card.enchanted_bonus_per_plus_one_counter * counters.of_type(Counters::Plus1Plus1).count
    end

    class Protections < SimpleDelegator
      def player
        select { |protection| protection.protects_player? }
      end
    end

    attr_accessor :zone
    # The mana it was cast with, as { color => amount } ("if {W}{W} was spent to cast it"), and whether
    # it was cast for its evoke cost (sacrificed when it enters).
    attr_writer :mana_spent
    # The X a permanent spell was cast with (nil when it had none).
    attr_accessor :x_value
    attr_accessor :evoked
    # Cast for its impending cost (Overlords): not a creature while it has a time counter.
    attr_accessor :impending
    # Cast for its bestow cost and still attached: an Aura enchantment rather than a creature (`bestowed_now?`).
    attr_accessor :bestowed
    # "You may have this enter as a copy of ...": a not-yet-copied 0/0 mustn't die to state-based
    # actions while its enters trigger is still asking (cleared once that's answered).
    attr_writer :copy_choice_pending
    # The zone the card was in when it entered the battlefield (nil for tokens and copies).
    # A spell cast from a graveyard keeps its graveyard zone until it resolves.
    attr_accessor :entered_from_zone
    # The number of the turn during which the current controller gained control of this permanent.
    attr_accessor :controlled_since_turn
    # Gift: the spell this permanent came from had its gift promised.
    attr_writer :gift_promised

    def gift_promised? = !!@gift_promised

    # A spell resolving into a permanent: the card was cast, so it knows how (kicked, evoked, what mana was spent,
    # the X it was cast with).
    def self.resolve_spell(game:, card:, owner: card.owner, controller: owner, from_zone: nil, enters_tapped: card.enters_tapped?, attach_to: nil, kicked: false, evoked: false, mana_spent: {}, value_for_x: nil, impending: false, transformed: false)
      counters = impending ? { "time" => card.impending_count } : {}
      enter(game:, card:, owner:, controller:, from_zone:, enters_tapped:, attach_to:, token: card.token?, copy: false, cast: true, kicked:, evoked:, mana_spent:, value_for_x:, counters:, impending:, transformed:)
    end

    # A card put onto the battlefield by an effect rather than cast (a flicker or reanimation, a token being created).
    # `face_down: true` is manifesting it (see `Game#manifest!`): a blank 2/2 creature that enters untapped.
    # `counters: { "finality" => 1 }` is "return it to the battlefield with a finality counter on it".
    def self.put_onto_battlefield(game:, card:, owner: card.owner, controller: owner, from_zone: nil, enters_tapped: card.enters_tapped?, attach_to: nil, face_down: false, counters: {}, transformed: false)
      enter(game:, card:, owner:, controller:, from_zone:, enters_tapped:, attach_to:, token: card.token?, copy: false, cast: false, face_down:, counters:, transformed:)
    end

    # A token that is a copy of `card`. The card itself stays where it is.
    def self.token_copy(game:, card:, owner: card.owner, controller: owner, enters_tapped: card.enters_tapped?)
      enter(game:, card:, owner:, controller:, from_zone: nil, enters_tapped:, attach_to: nil, token: true, copy: true, cast: false)
    end

    # 701.42, 712.21. The two physical cards retain their identities.
    # The combined face supplies the characteristics of a single permanent.
    def self.meld(first, second)
      return unless first.respond_to?(:meld_partner) && second.respond_to?(:meld_partner)
      return unless first.meld_partner == second.name && second.meld_partner == first.name
      return if first.equal?(second) || first.token? || second.token? || first.owner != second.owner
      return unless first.zone&.exile? && second.zone.equal?(first.zone) && first.game == second.game

      face = first.meld_face
      enter(game: first.game, card: first, owner: first.owner, controller: first.owner,
        from_zone: first.zone, enters_tapped: face.enters_tapped?, attach_to: nil, token: false,
        copy: false, cast: false, meld_face: face, other_component: second)
    end

    def self.enter(game:, card:, owner:, controller:, from_zone:, enters_tapped:, attach_to:, token:, copy:, cast:, kicked: false, evoked: false, mana_spent: {}, value_for_x: nil, face_down: false, counters: {}, impending: false, transformed: false, meld_face: nil, other_component: nil)
      enters_tapped = false if face_down
      enters_tapped = enters_tapped_after_replacements(game:, card:, enters_tapped:, controller:)
      card_zone = card.zone unless token || copy
      origin_zone = card.origin_zone unless token || copy
      card.begin_entering! if card.is_a?(Cards::Room)

      permanent = Magic::Permanent.new(game:, owner:, controller:, card:, kicked:, cast:, token:, copy:, face_down:, transformed:, meld_face:, other_component:)
      permanent.mana_spent = mana_spent
      permanent.gift_promised = card.gift_promised? if card.respond_to?(:gift_promised?)
      permanent.x_value = value_for_x
      permanent.copy_choice_pending = card.enters_as_copy? && !face_down
      permanent.evoked = evoked
      permanent.impending = impending

      # A face-down permanent has no abilities, so none of the card's "enters with counters" apply.
      entering = permanent.face
      permanent.entered_from_zone = origin_zone
      permanent.tap! if enters_tapped
      permanent.attach_to!(attach_to) if attach_to
      # Resolve replacements before applying entry-only instructions. A
      # creature exiled instead of entering never gets its entry counters.
      move = Effects::MovePermanentZone.new(source: permanent, target: permanent, from: from_zone, to: game.battlefield)
      resolved = Game::ReplacementEffectResolver.new(game: game).resolve(move)
      unless resolved.is_a?(Effects::MovePermanentZone) && resolved.to.battlefield?
        resolved.resolve!
        return permanent
      end

      add_entering_counters(permanent:, card: entering, value_for_x:, cast:, cast_from_hand: cast && origin_zone&.hand?, cast_from_graveyard: cast && origin_zone&.graveyard?)
      entering.extra_entering_counters.each { |counter_type, amount| permanent.add_counter(counter_type, amount:) } if entering.respond_to?(:extra_entering_counters)
      counters.each { |counter_type, amount| permanent.add_counter(counter_type, amount:) }
      add_additional_counters_for_entering(game:, permanent:) if entering.creature?
      # 614.12: "As this enters, choose ..." is part of the entry, not a trigger. Nobody gets priority before the
      # choice, and nothing can respond to it or counter it.
      game.add_choice(entering.entry_type_choice(permanent)) if entering.respond_to?(:entry_type_choice)
      game.add_choice(entering.entry_choice(permanent)) if entering.respond_to?(:entry_choice)
      resolved.resolve!
      move_card_to_battlefield(game:, card:, permanent:, from: card_zone)
      move_card_to_battlefield(game:, card: other_component, permanent:, from: card_zone) if other_component
      permanent.announce_unlocked_doors! if card.is_a?(Cards::Room)
      permanent
    end
    private_class_method :enter

    # `card` is the permanent's face: a face-down permanent has no abilities, so none of the card's "enters with counters".
    def self.add_entering_counters(permanent:, card:, value_for_x:, cast:, cast_from_hand:, cast_from_graveyard:)
      counters = card.entering_counters.to_a
      counters += card.entering_counters_if_cast.to_a if cast
      # "enters with X +1/+1 counters" (Jacked Rabbit's ravenous): the X it was cast with.
      counters += card.entering_counters_for_x(value_for_x.to_i).to_a if value_for_x
      counters += card.entering_counters_if_cast_from_hand.to_a if cast_from_hand
      counters += card.entering_counters_if_cast_from_graveyard.to_a if cast_from_graveyard
      counters.each { |counter_type, amount| permanent.add_counter(counter_type, amount:) }
    end
    private_class_method :add_entering_counters

    # The card leaves the zone it was in (exile, graveyard, hand, ...) along with the
    # permanent entering, unless something else already moved it: a replaced entry
    # (Containment Priest), or the permanent leaving again as it entered. Tokens and
    # copies made from a card leave that card be (`from` is nil for them).
    def self.move_card_to_battlefield(game:, card:, permanent:, from:)
      return if from.nil? || from.battlefield?
      return unless card.zone == from && permanent.zone&.battlefield?

      card.move_zone!(to: game.battlefield)
    end

    def self.add_additional_counters_for_entering(game:, permanent:)
      type = Abilities::Static::AdditionalCountersForEntering
      abilities = static_abilities(game, type).to_a + permanent.static_abilities.grep(type)
      abilities.each do |ability|
        amount = ability.additional_counters_for_entering(permanent)
        permanent.add_counter("+1/+1", amount: amount) if amount.positive?
      end
    end

    def self.enters_tapped_after_replacements(game:, card:, enters_tapped:, controller: nil)
      # "Creatures your opponents control enter tapped" (Authority of the Consuls): a static ability
      # answering `forces_creature_to_enter_tapped?(card, player)`.
      if !enters_tapped && card.creature? && controller &&
         game.battlefield.static_abilities.any? { _1.respond_to?(:forces_creature_to_enter_tapped?) && _1.forces_creature_to_enter_tapped?(card, controller) }
        return true
      end
      return enters_tapped unless enters_tapped && card.land?

      prevented = static_abilities(game, Abilities::Static::LandsEnterUntapped).any? do |ability|
        ability.lands_enter_untapped?(card)
      end

      !prevented
    end

    def self.static_abilities(game, type) = game.battlefield.static_abilities.of_type(type)

    def initialize(game:, owner:, card:, meld_face: nil, other_component: nil, controller: owner, token: false, cast: true, kicked: false, copy: false, face_down: false, transformed: false, timestamp: Permanents::ContinuousEffect.next_timestamp)
      @game = game
      # Enters with its back face up (a modal double-faced card played as its back face).
      @meld_face = meld_face
      @other_components = [other_component].compact
      @transformed = transformed
      @owner = owner
      @controller = controller
      @card = card
      @token = token
      @cast = cast
      @kicked = kicked
      @copy = copy
      @face_down = face_down
      @entered_face_down = face_down
      @base_types = face.types
      @attachments = []
      @turn_triggers = {}
      @turn_replacements = []
      @modifiers = []
      @tapped = false
      @types = face.types
      @keyword_grants = face.keyword_grants
      @keywords = face.keywords.dup
      @activated_abilities = face.activated_abilities
      @counters = Counters::Collection.new([])
      @damage = 0
      @regeneration_shields = 0
      @protections = Protections.new(face.protections.dup)
      @exiled_cards = Magic::CardList.new([])
      @pending_mana_ability_uses = 0
      @phased_out = false
      @prepared = false
      @timestamp = timestamp
      @controlled_since_turn = game.current_turn&.number
      @entered_turn = @controlled_since_turn
    end

    # True for a permanent that was cast as a spell during the current turn (Emrakul, the World Anew's protection).
    def cast_this_turn?
      cast? && @entered_turn == game.current_turn&.number
    end

    def kicked?
      @kicked
    end

    # The face of a double-faced card that's currently up (the card itself when it isn't
    # double-faced or hasn't transformed). Its characteristics and abilities are the permanent's. A face-down permanent
    # (manifest dread) is a bare 2/2 creature: its face is a `Cards::FaceDownCreature`, whatever the card is.
    def face
      return face_down_card if face_down?

      @meld_face || (@transformed ? card.back_face : card)
    end

    def transformed? = @transformed || false

    def face_down? = @face_down || false

    # Whether it entered the battlefield face down (still true after it is turned face up).
    def entered_face_down? = @entered_face_down || false

    def face_down_card
      @face_down_card ||= Cards::FaceDownCreature.new(game: game, owner: owner)
    end

    # Rule 701.40f / 708.8: the permanent's controller may turn it face up at any time they have priority, for its mana
    # cost if it's a creature card. `Actions::TurnFaceUp` does that; this is the turning itself. A static ability
    # answering `prevents_turning_face_up?(permanent)` (Unable to Scream) stops it. Fires `Events::TurnedFaceUp`.
    def turn_face_up!
      return false unless can_be_turned_face_up?

      @face_down = false
      @base_types = face.types
      @keyword_grants = face.keyword_grants
      @activated_abilities = face.activated_abilities
      @state_triggered_abilities = nil
      apply_continuous_effects!
      game.notify!(Events::TurnedFaceUp.new(permanent: self))
      true
    end

    def can_be_turned_face_up?
      face_down? && game.battlefield.static_abilities.none? { _1.respond_to?(:prevents_turning_face_up?) && _1.prevents_turning_face_up?(self) }
    end

    # Free-form per-permanent state for cards that level up or remember something (Figure of Fable).
    def state = (@state ||= {})

    # Sets `state[key]` to true until `player`'s next turn begins ("until your next turn": Ral, Leyline Prodigy;
    # Tamiyo, Seasoned Scholar). It is cleared before that player untaps, whoever else's turns come first.
    def remember_until_turn_of!(key, player)
      state[key] = true
      (@state_until_turn_of ||= {})[key] = player
    end

    def expire_until_turn_of!(player)
      protections.reject! { |protection| protection.until_turn_of == player }
      modifiers.reject! { |modifier| modifier.until_turn_of == player }
      return unless @state_until_turn_of

      expired = @state_until_turn_of.select { |_key, owner| owner == player }.keys
      expired.each do |key|
        state.delete(key)
        @state_until_turn_of.delete(key)
      end
    end

    # A Class enchantment's level (it enters at level 1).
    def level = state.fetch(:level, 1)

    def level_up!
      state[:level] = level + 1
      game.notify!(Events::ClassLevelGained.new(permanent: self, level: level))
    end

    # False for a Class's ability (class or instance) from a level it hasn't reached (ClassEnchantment.level_abilities).
    def ability_level_reached?(ability)
      !face.respond_to?(:ability_level) || face.ability_level(ability.is_a?(Class) ? ability : ability.class) <= level
    end

    def activated_abilities
      return @activated_abilities unless face.respond_to?(:ability_level)

      @activated_abilities.select { ability_level_reached?(_1) }
    end

    def mana_spent = @mana_spent || {}
    def evoked? = !!@evoked

    def impending? = !!@impending

    # Impending: a creature again once the last time counter is gone.
    def impending_now? = impending? && counters.of_type(Counters::Time).any?

    def bestowed? = !!@bestowed

    # Bestow: an Aura while attached; once the host is gone it is a creature again (702.103f).
    def bestowed_now? = bestowed? && !attached_to.nil?

    # Modified (CR 700.9): has a counter on it, is equipped (any Equipment, whoever controls it), or is enchanted by an
    # Aura its controller controls.
    def modified?
      counters.any? || attachments.any? { _1.type?("Equipment") || _1.controller == controller }
    end

    def copy_choice_pending? = !!@copy_choice_pending

    # "If {W}{W} was spent to cast it": at least `amount` mana of `color` went into casting this.
    def mana_spent?(color, amount = 1) = mana_spent.fetch(color, 0) >= amount

    def copiable_card
      copied_card || face
    end

    # "This permanent becomes a copy of <card> until end of turn": the copy wears off in the cleanup step.
    def become_copy_until_eot!(card)
      self.copied_card = card
      @copy_until_eot = true
      apply_continuous_effects!
    end

    # A `CharacteristicSetting#set_name` ("... named Legitimate Businessperson") overrides the card's name.
    def name = name_override || copiable_card.name
    # A token has no mana cost, so its mana value is 0.
    def cmc = @mana_cost_removed || !copiable_card.respond_to?(:cmc) ? 0 : copiable_card.cmc
    def mana_value = @mana_cost_removed || !copiable_card.respond_to?(:mana_value) ? 0 : copiable_card.mana_value
    # A color set by continuous effects (layer 5 -- ContinuousEffects resolves any competing
    # Modifications::Color/CharacteristicSetting#set_colors by timestamp), else the card's colors.
    def colors
      color_override || copiable_card.colors
    end

    def colorless? = colors.empty?
    def multi_colored? = colors.count > 1

    def apply_continuous_effects!
      Magic::Permanents::ContinuousEffects.new(game: game, permanent: self).apply!
    end

    def types=(types)
      @types = types
    end

    def power=(power)
      @power = power
    end

    def toughness=(toughness)
      @toughness = toughness
    end

    def keywords=(keywords)
      @keywords = keywords
    end

    def activated_abilities=(abilities)
      @activated_abilities = abilities
    end

    # With no `card:`, turns a double-faced card over (rule 701.28): the other face's
    # characteristics and abilities take over, the physical card stays the same (so it still
    # goes to the graveyard as the front face) and `Events::PermanentTransformed` fires.
    # With `card:`, swaps in another card object outright (Fable of the Mirror-Breaker).
    def transform!(card: nil)
      unless card
        raise "#{name} is not a double-faced card" unless self.card.back_face

        @transformed = !@transformed
        @keyword_grants = face.keyword_grants
        apply_continuous_effects!
        game.notify!(Events::PermanentTransformed.new(permanent: self))
        return self
      end

      @card = card
      @base_types = card.types
      @types = card.types
      @keyword_grants = card.keyword_grants
      @activated_abilities = card.activated_abilities.map { |ability| ability.new(source: self) }
      apply_continuous_effects!
      self
    end

    def room? = card.is_a?(Cards::Room)

    # A Room enters with a door unlocked, which "when you unlock this door" abilities see.
    def announce_unlocked_doors!
      card.entered_unlocked_doors.each { |door| game.notify!(Events::DoorUnlocked.new(permanent: self, door: door)) }
    end

    # Unlocks a locked door of this Room. Fires `Events::DoorUnlocked`, and `Events::RoomFullyUnlocked` when that was the
    # last locked door. Returns whether anything was unlocked.
    def unlock_door!(door)
      return false unless room? && card.unlock!(door)

      refresh_room_abilities!
      game.notify!(Events::DoorUnlocked.new(permanent: self, door: card.door(door)))
      game.notify!(Events::RoomFullyUnlocked.new(permanent: self)) if card.fully_unlocked?
      true
    end

    # Locks an unlocked door (the abilities of a locked door are lost).
    def lock_door!(door)
      return false unless room? && card.lock!(door)

      refresh_room_abilities!
      true
    end

    def keyword_grant_modifiers
      modifiers.select { |modifier| modifier.is_a?(Permanents::Modifications::KeywordGrant) }
    end

    def inspect
      "#<Magic::Permanent name:#{card.name} controller:#{controller.name}>"
    end

    def state_triggered_abilities
      @state_triggered_abilities ||= face.state_triggered_abilities.map { |ability| ability.new(source: self) }
    end

    alias_method :to_s, :inspect

    def controller?(other_controller)
      controller == other_controller
    end

    def controller=(other_controller)
      game.current_turn&.combat&.remove_from_combat(self) if controller != other_controller
      @controller = other_controller
      @controlled_since_turn = game.current_turn&.number
    end

    # "Gain control of target creature until end of turn": control returns to the
    # previous controller at cleanup. Layer 2 (613): stacked as an ordered list of
    # ControlChangeEffects rather than a single slot, so two such effects on the
    # same permanent in one turn revert correctly instead of the second clobbering
    # the first's memory of who to revert to.
    def gain_control_until_eot!(player)
      control_change_effects << Permanents::ControlChangeEffect.new(controller: player, previous_controller: controller, until_eot: true)
      self.controller = player
    end

    def end_control_by!(player)
      return unless control_change_effects.any? { _1.controller == player }

      previous = control_change_effects.first.previous_controller
      control_change_effects.delete_if { _1.controller == player }
      control_change_effects.each do |effect|
        effect.previous_controller = previous
        previous = effect.controller
      end
      self.controller = previous if controller == player
    end

    def control_change_effects
      @control_change_effects ||= []
    end

    # "You control enchanted permanent." (Confiscate): the Aura's controller controls this permanent for as long as the
    # Aura stays attached to it (`Permanents::Enchantment#attach_to!` / `#detach!` and leaving the battlefield call
    # these two).
    def gain_control_while_attached!(attachment)
      control_change_effects << Permanents::ControlChangeEffect.new(controller: attachment.controller, previous_controller: controller, until_eot: false, source: attachment)
      self.controller = attachment.controller
    end

    def attachment_removed!(attachment)
      lapsed, @control_change_effects = control_change_effects.partition { _1.source == attachment && !_1.until_eot? }
      return if lapsed.empty?

      self.controller = control_change_effects.max_by(&:timestamp)&.controller || lapsed.min_by(&:timestamp).previous_controller
    end

    # Rule 302.6: a creature's {T} abilities and its ability to attack need it to have been under its
    # controller's control continuously since their most recent turn began, unless it has haste.
    def summoning_sick?
      return false unless creature?
      return false if haste?
      return false unless @controlled_since_turn

      latest_turn = game.latest_turn_number_of(controller)
      latest_turn.nil? || @controlled_since_turn >= latest_turn
    end

    # "Until your next turn" for an effect that began when this permanent came under its controller's control (Kardur):
    # true until the controller begins another turn.
    def before_controllers_next_turn?
      return false unless @controlled_since_turn

      latest_turn = game.latest_turn_number_of(controller)
      latest_turn.nil? || @controlled_since_turn >= latest_turn
    end

    def opponents
      game.opponents(controller)
    end

    def token?
      @token
    end

    def all_creature_types?
      return false if lost_creature_types?

      @gained_all_creature_types || copiable_card.all_creature_types? || attachments.any? { _1.card.grants_all_creature_types? }
    end

    def ring_bearer?
      !!@ring_bearer
    end

    # 903.3. Token copies can share their backing card with a commander.
    def component_cards
      token? || copy? ? @other_components.dup : [card, *@other_components]
    end

    def commander_cards = component_cards.select { owner.commander_card?(_1) }
    def commander? = commander_cards.any?

    # 730.2b. An object merging underneath does not cause a new entry.
    def merge_under!(component)
      raise ArgumentError, "Invalid component" unless zone&.battlefield? && component.owner == owner &&
        component.game == game && !component.zone&.battlefield? && !component_cards.include?(component)

      component.move_zone!(to: game.battlefield)
      @other_components << component
      self
    end

    def move_other_components!(destination)
      @other_components.each { _1.move_zone!(to: destination) if _1.zone&.battlefield? }
    end

    def copy?
      @copy
    end

    def cast?
      @cast
    end

    def entered_from_graveyard? = entered_from_zone&.graveyard? || false

    def move_zone!(from: zone, to:)
      trigger_effect(:move_permanent_zone, target: self, from: from, to: to)
    end

    # Permanents can only exist on the battlefield.
    def zone=(new_zone)
      @zone = new_zone&.battlefield? ? new_zone : nil
    end

    def replacement_effect_for(context) = replacement_effects_for(context).first

    def replacement_effects_for(context)
      # A finality counter is not an ability, so it works even on a permanent that lost all abilities.
      candidates = finality_replacements
      candidates += face.replacement_effects.to_a + @turn_replacements unless lost_all_abilities?

      candidates.filter_map do |matcher, replacement_effect|
        next unless replacement_matcher_applies?(matcher, context.effect)

        replacement_key = [object_id, replacement_effect]
        next if context.applied_replacement_keys.include?(replacement_key)

        replacement = replacement_effect.new(receiver: self)
        replacement if replacement.applies_with_context?(context)
      end
    end

    def replacement_matcher_applies?(matcher, effect)
      case matcher
      when nil
        true
      when Class
        effect.is_a?(matcher)
      else
        matcher == effect.class
      end
    end

    def receive_event(event)
      dispatch_lifecycle_triggers(event)
      dispatch_event_handlers(event)
      dispatch_turn_triggers(event)
    end

    # "If a creature with a finality counter on it would die, exile it instead."
    def finality_replacements
      return [] unless counters.of_type(Counters::Finality).any? && creature?

      [[Effects::MovePermanentZone, ReplacementEffect::ExileInsteadOfDying]]
    end

    # A replacement effect that lasts until end of turn ("if it would die this turn, exile it instead").
    def register_turn_replacement(matcher, replacement_effect)
      @turn_replacements << [matcher, replacement_effect]
    end

    def register_turn_trigger(event_class, trigger_class)
      @turn_triggers[event_class] = Array(@turn_triggers[event_class]) + [trigger_class]
    end

    # "It gains 'Whenever ~ deals combat damage to a player, ...'" with no duration (Kellan, Planar Trailblazer): a
    # triggered ability the permanent has from now on. Like its printed ones, it stops while it has lost all abilities.
    def grant_trigger!(event_class, trigger_class)
      granted_triggers[event_class] = Array(granted_triggers[event_class]) + [trigger_class]
    end

    def granted_triggers
      @granted_triggers ||= {}
    end

    def entered_the_battlefield!(event)
      dispatch_lifecycle_triggers(event)
    end

    def protected_from?(card, spell: nil)
      @protections.any? { |protection| protection.protected_from?(card, spell: spell) }
    end

    # "Target creature gets -2/-0 until your next turn."
    def modify_power_until_turn_of!(player, power)
      modify_power(power, until_eot: false)
      modifiers.last.until_turn_of = player
    end

    # "Target creature gets -2/-0 until your next turn" (either or both of power and toughness).
    def modify_power_toughness_until_turn_of!(player, power, toughness)
      modify_power(power, until_eot: false)
      modifiers.last.until_turn_of = player
      modify_toughness(toughness, until_eot: false)
      modifiers.last.until_turn_of = player
    end

    # "Loses flying until your next turn."
    def lose_keyword_until_turn_of!(keyword, player)
      lose_keyword!(keyword, until_eot: false)
      modifiers.last.until_turn_of = player
    end

    # "Gains all creature types. (This effect doesn't end.)"
    def gain_all_creature_types!
      @gained_all_creature_types = true
    end

    def gains_protection_from_color(color, until_eot: false, until_turn_of: nil)
      @protections << Protection.from_color(color, until_eot: until_eot, until_turn_of: until_turn_of)
    end

    # "Gains protection from each color until your next turn" (`player`'s next turn begins).
    def gains_protection_from_each_color_until_turn_of!(player)
      %i[white blue black red green].each { gains_protection_from_color(_1, until_turn_of: player) }
    end

    def permanent?
      true
    end

    def tap!
      return if tapped?
      @tapped = true

      tapped_event = Events::PermanentTapped.new(
        permanent: self,
      )
      game.notify!(tapped_event)
    end

    def cannot_untap_next_turn!
      @cannot_untap_next_turn = true
    end

    def mode_chosen_this_turn?(mode)
      modes_chosen_this_turn.include?(mode)
    end

    def choose_mode_this_turn!(mode)
      modes_chosen_this_turn << mode
    end

    def modes_chosen_this_turn
      @modes_chosen_this_turn ||= []
    end

    # For "choose one that hasn't been chosen" with no turn limit (the choice is remembered while the permanent stays).
    def mode_chosen?(mode)
      modes_chosen.include?(mode)
    end

    def choose_mode!(mode)
      modes_chosen << mode
    end

    def modes_chosen
      @modes_chosen ||= []
    end

    def triggered_once_this_turn?(key)
      triggered_once_keys_this_turn.include?(key)
    end

    def trigger_once_this_turn!(key)
      triggered_once_keys_this_turn << key
    end

    def triggered_once_keys_this_turn
      @triggered_once_keys_this_turn ||= []
    end

    # "This ability triggers only once." Unlike the per-turn pair above, never reset.
    def triggered_ever?(key)
      triggered_ever_keys.include?(key)
    end

    def trigger_ever!(key)
      triggered_ever_keys << key
    end

    def triggered_ever_keys
      @triggered_ever_keys ||= []
    end

    # For "activate only once each turn": the ability classes activated this turn.
    def activated_this_turn?(ability_class)
      abilities_activated_this_turn.include?(ability_class)
    end

    def activated_this_turn!(ability_class)
      abilities_activated_this_turn << ability_class
    end

    # For "activate only once": never reset, since this permanent is the object that was activated.
    def activated_ever?(ability_class)
      (@abilities_activated_ever ||= []).include?(ability_class)
    end

    def activated_ever!(ability_class)
      (@abilities_activated_ever ||= []) << ability_class
    end

    def abilities_activated_this_turn
      @abilities_activated_this_turn ||= []
    end

    def untap_during_untap_step
      if cannot_untap_next_turn
        @cannot_untap_next_turn = false
        return
      end

      return if attachments.any?(&:does_not_untap_during_untap_step?)
      return if card.respond_to?(:skips_untap_step?) && card.skips_untap_step?(self)
      return if choose_not_to_untap && card.respond_to?(:may_choose_not_to_untap?) && card.may_choose_not_to_untap?

      untap!
    end

    # "You may choose not to untap ~ during your untap step": the controller sets this before the untap step; it
    # applies only to a card that defines `may_choose_not_to_untap?`.
    attr_accessor :choose_not_to_untap

    # An untap that happens in another player's untap step (Prop Room). A stun counter is removed instead.
    def untap_during_other_players_untap_step
      untap!
    end

    def untap!
      return if untapped?
      return if attachments.any? { _1.card.prevents_untapping? }
      if @counters.of_type(Counters::Stun).any?
        @counters.remove_first(Counters::Stun)
        return
      end
      @tapped = false

      untapped_event = Events::PermanentUntapped.new(
        permanent: self,
      )
      game.notify!(untapped_event)
    end

    def tapped?
      @tapped
    end

    def untapped?
      !tapped?
    end

    # Rule 701.19: creates a regeneration shield, a replacement effect for the next time this
    # permanent would be destroyed this turn (see #destroy!). Shields expire in the cleanup step.
    def regenerate!
      @regeneration_shields += 1
    end

    def regeneration_shield?
      @regeneration_shields.positive?
    end

    # Uses a shield: instead of being destroyed, the permanent is tapped, has all damage removed
    # from it and is removed from combat.
    def regenerated!
      @regeneration_shields -= 1
      @damage = 0
      @marked_for_death = false
      tap!
      game.current_turn&.combat&.remove_from_combat(self)
      game.notify!(Events::Regenerated.new(permanent: self))
    end

    def static_abilities
      return [] if lost_all_abilities?

      (copiable_card.static_abilities.select { ability_level_reached?(_1) } + station_static_abilities).map { |ability| ability.new(source: self) }
    end

    def charge_counters = counters.of_type(Counters::Charge).size

    # The "N+ |" lines of a Spacecraft (see Cards::Spacecraft) that its charge counters have reached.
    def station_levels_reached
      return [] unless card.respond_to?(:station_levels)

      card.station_levels.select { |level| charge_counters >= level.threshold }
    end

    def additional_lands_per_turn
      card.additional_lands_per_turn + station_levels_reached.sum(&:additional_lands)
    end

    def station_static_abilities
      return [] unless card.respond_to?(:station_levels)

      creature_at = card.station_creature_threshold
      creature = creature_at && charge_counters >= creature_at ? [Abilities::Static::StationCreature] : []
      station_levels_reached.flat_map(&:static_abilities) + creature
    end

    # "It loses all abilities": its own keywords, activated, triggered, static and
    # replacement abilities stop working for as long as it stays on the battlefield.
    # Abilities other effects grant it still apply.
    def lose_all_abilities!
      @lost_all_abilities = Permanents::ContinuousEffect.next_timestamp
      apply_continuous_effects!
    end

    # "It loses all abilities until end of turn": restored by `cleanup!`.
    # Tracked in its own flag so it never ends an indefinite `lose_all_abilities!` (CR 611.2).
    def lose_all_abilities_until_eot!
      @lost_abilities_until_eot = Permanents::ContinuousEffect.next_timestamp
      apply_continuous_effects!
    end

    # The end of a "loses all abilities until ..." effect.
    def restore_abilities!
      @lost_all_abilities = false
      apply_continuous_effects!
    end

    def ability_loss_timestamp
      [@lost_all_abilities, @lost_abilities_until_eot].grep(Integer).max || -1
    end

    def lost_all_abilities?
      !!(@lost_all_abilities || @lost_abilities_until_eot || lost_all_abilities_by_effect)
    end

    def alive?
      return true unless creature?
      (toughness - damage).positive? && toughness > 0
    end

    # Rule 701.7: indestructible permanents can't be destroyed. Returns whether it was destroyed.
    # `regenerate: false` is "it can't be regenerated" (Rapid Hybridization): a regeneration shield is not used.
    def destroy!(regenerate: true)
      return false if game.leaving_together?(self) || indestructible?
      protections = []
      protections << :shield if @counters.of_type(Counters::Shield).any?
      protections.concat(attachments.select { _1.card.respond_to?(:umbra_armor?) && _1.card.umbra_armor?(self, _1) })
      protections << :regenerate if regenerate && regeneration_shield?
      if protections.any?
        effect = Effects::DestroyTarget.new(source: self, target: self)
        choice = controller.choose_replacement_effect(
          effect: effect, replacement_effects: protections,
          replacement_context: Game::ReplacementEffectContext.new(effect: effect),
        )
        case choice
        when :shield then use_shield_counter!
        when :regenerate then regenerated!
        else use_umbra_armor!(choice)
        end
        return false
      end

      put_into_graveyard!
      true
    end

    # Umbra armor (702.89): "If enchanted permanent would be destroyed, instead remove all damage from it and destroy
    # this Aura." An Aura card answers `umbra_armor?(host, aura)`. Returns whether the destruction was replaced.
    def use_umbra_armor!(armor = nil)
      armor ||= attachments.find { _1.card.respond_to?(:umbra_armor?) && _1.card.umbra_armor?(self, _1) }
      return false unless armor

      @damage = 0
      armor.put_into_graveyard!
      true
    end

    # A shield counter: "If it would be dealt damage or destroyed, remove a shield counter from it instead."
    # Returns whether one was removed (and so the damage or destruction is prevented).
    def use_shield_counter!
      return false if @counters.of_type(Counters::Shield).none?

      @counters.remove_first(Counters::Shield)
      true
    end

    # Moves the permanent to its controller's graveyard whether or not it is indestructible.
    # Use this (not #destroy!) for sacrifice and for state-based actions that aren't "destroy".
    # A token or copy has no card of its own to move (a token copy of a card
    # leaves that card where it is).
    def put_into_graveyard!
      return if game.leaving_together?(self)
      move_zone!(to: owner.graveyard)
      # (A replacement effect may have sent the card elsewhere already: exile, or shuffled into the library.)
      unless copy? || token? || game.leaving_together?(card) || card.zone&.exile? || card.zone&.library?
        card.move_zone!(to: owner.graveyard)
      end
    end

    # One instruction moving several permanents uses a single pre-event
    # battlefield, including for triggers on the first permanent to leave.
    def self.move_together(permanents, &move)
      group = permanents.to_a.compact.uniq
      return if group.empty?

      group.first.game.simultaneous_zone_changes { group.each(&move) }
    end

    def sacrifice!
      game.notify!(Events::PermanentSacrificed.new(permanent: self))
      put_into_graveyard!
    end

    def exile!
      move_zone!(to: game.exile)
      card.move_zone!(to: game.exile) unless copy? || token? || card.zone&.exile?
    end

    # "Exile this, then return it to the battlefield transformed under its owner's control" (the Alchemy-style
    # flip of Ajani, Nacatl Pariah and friends). It is a new object, so the result is a fresh permanent.
    def exile_and_return_transformed!
      returning = card
      exile!
      Permanent.put_onto_battlefield(game:, card: returning, owner:, from_zone: game.exile, transformed: true).tap do |permanent|
        permanent.loyalty if permanent.planeswalker? # fixes the starting loyalty now, while "this turn" counts still hold
      end
    end

    def return_to_hand
      move_zone!(to: owner.hand)
      # A token (or a copy) has no card of its own to put in the hand: it ceases to exist.
      # (A replacement effect may have exiled it instead.)
      card.move_zone!(to: owner.hand) unless copy? || token? || game.leaving_together?(card) || card.zone&.exile?
    end

    def can_activate_ability?(ability)
      face.can_activate_ability?(ability) && attachments.all? { |attachment| attachment.can_activate_ability?(ability) }
    end

    # Can `source` (a card, permanent or token) target this permanent when `controller` is the
    # player casting the spell or controlling the ability? Every targeting path asks this, so
    # shroud, hexproof, "hexproof from" and protection are enforced in one place.
    def can_be_targeted_by?(source, controller: source.controller, spell: nil)
      return true if source.nil?
      return false if shroud?

      opposing = opponents.include?(controller)
      return false if opposing && hexproof? && !hexproof_ignored?
      return false if opposing && source.colors.any? { hexproof_from?(_1) }
      return false if opposing && hexproof_from_type?(source)
      return false if opposing && face.respond_to?(:hexproof_from_abilities?) && face.hexproof_from_abilities? && !(spell.nil? ? spell_source?(source) : spell)

      !protected_from?(source, spell: spell)
    end

    # Without an explicit answer from the caller, a targeting source is a spell only when it is a card on the stack (or
    # not in any zone, as in a bare `Card(...)`). A card in a hand, graveyard or exile is the source of an ability
    # (cycling, a graveyard ability); a permanent or an ability object is one too.
    def spell_source?(source)
      source.is_a?(Magic::Card) && (source.zone.nil? || source.zone.stack?)
    end

    # Nowhere to Run: "can be the targets of spells and abilities as though they didn't have hexproof".
    def hexproof_ignored?
      game.battlefield.static_abilities.of_type(Abilities::Static::IgnoreHexproof).any? { _1.ignores_hexproof_of?(self) }
    end

    # Nowhere to Run: "Ward abilities of those creatures don't trigger."
    def ward_suppressed?
      game.battlefield.static_abilities.of_type(Abilities::Static::IgnoreHexproof).any? { _1.suppresses_ward_of?(self) }
    end

    def can_attack?
      (lost_all_abilities? || face.can_attack?) && attachments.all?(&:can_attack?) && !combat_forbidden_by_attachment?
    end

    def can_block?(permanent)
      !prevented_from_blocking? && !(game.current_turn.nonflyers_cant_block? && !flying?) &&
        (lost_all_abilities? || face.can_block?(permanent)) &&
        attachments.all? { |attachment| attachment.can_block?(permanent) } && !combat_forbidden_by_attachment?
    end

    # An Aura whose "can't attack or block" depends on the enchanted creature (Dog Umbra) answers
    # `forbids_enchanted_combat?(host, aura)`; Auras that always forbid it just override `can_attack?`/`can_block?`.
    def combat_forbidden_by_attachment?
      attachments.any? { _1.card.respond_to?(:forbids_enchanted_combat?) && _1.card.forbids_enchanted_combat?(self, _1) }
    end

    # What a creature's combat damage is based on: normally its power, but its toughness while
    # something says so (Bark of Doran).
    def combat_damage_amount
      assigns_toughness_damage? ? toughness : power
    end

    # "Until end of turn, target creature assigns combat damage equal to its toughness rather than its power."
    def assign_toughness_damage_this_turn!
      @toughness_damage_until_eot = true
    end

    def assigns_toughness_damage?
      !!@toughness_damage_until_eot || attachments.any? { _1.card.assigns_toughness_damage?(self) }
    end

    # "Target creature can't be blocked this turn."
    def cant_be_blocked_this_turn!
      @unblockable_on_turn = game.current_turn.number
    end

    def unblockable_this_turn?
      !@unblockable_on_turn.nil? && @unblockable_on_turn == game.current_turn.number
    end

    def can_be_blocked?(blocker)
      return false if unblockable_this_turn?

      lost_all_abilities? || face.can_be_blocked?(blocker)
    end

    def maximum_blockers
      lost_all_abilities? ? nil : face.maximum_blockers
    end

    def must_be_blocked?
      must_be_blocked_this_turn? || (!lost_all_abilities? && face.must_be_blocked?)
    end

    # "... must be blocked this turn if able." (Joraga Invocation): an effect, not an ability, so losing all
    # abilities doesn't end it.
    def must_be_blocked_this_turn!
      @must_be_blocked_on_turn = game.current_turn.number
    end

    # "Prevent all combat damage that would be dealt to it this turn." (Fleeting Flight); `Effects::DealCombatDamage`
    # checks it.
    def prevent_combat_damage_to_this_turn!
      @combat_damage_prevented_on_turn = game.current_turn.number
    end

    def combat_damage_to_prevented_this_turn?
      !@combat_damage_prevented_on_turn.nil? && @combat_damage_prevented_on_turn == game.current_turn.number
    end

    def must_be_blocked_this_turn?
      !@must_be_blocked_on_turn.nil? && @must_be_blocked_on_turn == game.current_turn.number
    end

    # "This creature can't attack alone." / "...can't block alone." Checked against the whole declared set in combat.
    def cant_attack_alone? = !lost_all_abilities? && face.cant_attack_alone?
    def cant_block_alone? = !lost_all_abilities? && face.cant_block_alone?

    def must_attack?
      unconditional_attack_requirements.positive? || goaded? || required_defenders.any?
    end

    # 508.1d, 701.15b-d. Each distinct goader creates two requirements.
    # A planeswalker satisfies the general attack but is not another player.
    def attack_score(defender)
      return 0 unless defender

      goaders = goaded_by
      unconditional_attack_requirements + required_defenders.count(defender) +
        goaders.size + (defender.is_a?(Player) ? (goaders - [defender]).size : 0)
    end

    def unconditional_attack_requirements
      printed = !lost_all_abilities? && face.must_attack? ? 1 : 0
      printed + required_defenders.count(nil) +
        attachments.count { _1.card.forces_enchanted_to_attack? && !_1.lost_all_abilities? && !_1.phased_out? } +
        game.battlefield.static_abilities.of_type(Abilities::Static::MustAttack).count { _1.conditions_met? && _1.applies_to?(self) }
    end

    def must_attack_this_turn!(defender = nil)
      @attack_requirements = [] unless @must_attack_turn == game.current_turn.number
      @must_attack_turn = game.current_turn.number
      @attack_requirements << defender
    end

    def required_defenders
      @must_attack_turn == game.current_turn.number ? Array(@attack_requirements) : []
    end

    def goaded_by
      attachments.filter_map do |aura|
        aura.controller if aura.card.goads_enchanted? && !aura.lost_all_abilities? && !aura.phased_out?
      end.uniq
    end

    def goaded? = goaded_by.any?

    def maximum_attackers_blocked
      lost_all_abilities? ? 1 : face.maximum_attackers_blocked
    end


    # Rule 514.2: damage wears off, and "until end of turn" effects end, as the cleanup step begins.
    def cleanup!
      @damage = 0
      @marked_for_death = false
      @turn_triggers = {}
      @turn_replacements = []
      @regeneration_shields = 0
      @modes_chosen_this_turn = []
      @triggered_once_keys_this_turn = []
      @abilities_activated_this_turn = []
      @toughness_damage_until_eot = false
      @lost_abilities_until_eot = false
      remove_until_eot_protections!
      remove_until_eot_modifiers!
      if @copy_until_eot
        @copy_until_eot = false
        self.copied_card = nil
      end
      expire_control_change_effects!
      apply_continuous_effects!
    end

    def can_have_counters?
      attachments.none? { _1.card.prevents_counters? }
    end

    def add_counter(counter_type, amount: 1)
      trigger_effect(:add_counter, counter_type: counter_type, target: self, amount: amount)
    end

    def remove_counter(counter_type:, amount: 1)
      trigger_effect(:remove_counter, counter_type: counter_type, target: self, amount: amount)
    end

    # Raw mutation, with no event/replacement-effect pipeline. Only for
    # Effects::AddCounterToPermanent/RemoveCounterFromPermanent to call as part of
    # resolving those effects -- everywhere else should go through add_counter/
    # remove_counter above so replacement effects (e.g. Doubling Season) apply.
    def put_counters!(counter_type, amount: 1)
      resolved = Counters[counter_type]
      # A planeswalker's loyalty is a number, not a counter list: "put a loyalty counter on ~" raises it.
      return change_loyalty!(amount) if planeswalker? && resolved.name == "Magic::Counters::Loyalty"

      @counters = Counters::Collection.new(@counters + Array.new(amount) { resolved.new })
      if amount.positive? && resolved <= Counters::KeywordCounter
        timestamp = Permanents::ContinuousEffect.next_timestamp
        @counters.of_type(resolved).each { _1.timestamp = timestamp }
      end
      # Like a pump (Permanents::Modifications), a +1/+1 counter changes power and toughness at once, not at the next
      # state-based-action check: that check waits while a choice is pending (explore's graveyard choice, a scry, ...).
      apply_continuous_effects!
    end

    def take_counters!(counter_type, amount: 1)
      removable_counters = @counters.first_of_type(counter_type, amount)
      if removable_counters.count < amount
        raise "Not enough #{counter_type} counters to remove"
      end

      removable_counters.each { |counter| @counters.delete(counter) }
      apply_continuous_effects!
    end

    def target_choices
      card.target_choices(self)
    end

    # "Exile target permanent until ~ leaves the battlefield" (rule 610.3). Does nothing if
    # this permanent has already left; a token exiled this way is gone for good.
    def exile_until_leaves!(target)
      exile_group_until_leaves!([target])
    end

    def exile_group_until_leaves!(targets)
      return unless zone&.battlefield?

      Permanent.move_together(targets, &:exile!)
      targets.flat_map(&:component_cards).each do |component|
        next unless component.zone&.exile?

        cards_exiled_until_leaves << [component, component.zone_version]
      end
    end

    # "Exile that card until ~ leaves the battlefield" for a card in a hand (Kitesail Freebooter). Under 610.3c the card
    # goes back to its previous zone, its owner's hand.
    def exile_card_from_hand_until_leaves!(card)
      return unless zone&.battlefield?

      trigger_effect(:exile, target: card)
      cards_exiled_until_leaves << [card, card.zone_version, :hand] if card.zone&.exile?
    end

    def cards_exiled_until_leaves
      @cards_exiled_until_leaves ||= []
    end

    # Called as this permanent leaves the battlefield (610.3c: not a trigger, so it also happens when its controller
    # leaves the game). Each card goes back unless it has left exile since.
    def return_cards_exiled_until_leaves!
      cards, @cards_exiled_until_leaves = cards_exiled_until_leaves, []
      cards.each do |card, version, destination|
        next unless card.zone&.exile? && card.zone_version == version

        if destination == :hand
          card.move_to_hand!(card.owner)
        else
          Permanent.put_onto_battlefield(game:, card:, owner: card.owner, from_zone: card.zone)
        end
      end
    end

    # Exiles a card "with" this permanent, remembering the turn ("cards exiled with
    # Maralen this turn").
    def exile_with_this!(card)
      trigger_effect(:exile, target: card)
      exiled_cards << card
      turns_cards_were_exiled[card] = game.current_turn.number
    end

    def exiled_with_this_this_turn?(card)
      exiled_cards.include?(card) && card.origin_zone&.exile? && turns_cards_were_exiled[card] == game.current_turn.number
    end

    def turns_cards_were_exiled
      @turns_cards_were_exiled ||= {}.compare_by_identity
    end

    def remove_from_exile(card)
      @exiled_cards = Magic::CardList.new(@exiled_cards.to_a - [card])
      game.exile.remove(card)
    end

    def trigger_effect(effect, source: self, **args)
      card.trigger_effect(effect, source: source, **args)
    end

    # `create_token(token: Tokens::Treasure)`; the token is under `controller`'s control.
    def create_token(token:, amount: 1, controller: self.controller, **args)
      trigger_effect(:create_token, token_class: token, amount: amount, controller: controller, **args)
    end

    def add_choice(choice, **args)
      card.add_choice(choice, **args)
    end

    def phased_out?
      @phased_out
    end

    def prepared?
      @prepared
    end

    def prepare!
      @prepared = true
    end

    def unprepare!
      @prepared = false
    end

    def phase_out!(with: nil)
      return if phased_out?

      @phased_out = true
      @phased_with = with
      game.current_turn&.combat&.remove_from_combat(self)
      attachments.each { _1.phase_out!(with: self) }
    end

    def phase_in!(with: nil)
      return unless phased_out? && @phased_with == with

      @phased_out = false
      @phased_with = nil
      attachments.each { _1.phase_in!(with: self) }
    end

    def devotion(color)
      card.cost.devotion(color)
    end

    # Fires +trigger_class+ for this permanent (queued or run at once), counting
    # trigger doublers. Public for triggers the engine adds itself (offspring).
    def perform_trigger!(trigger_class, event)
      doublers = game.battlefield.static_abilities
        .of_type(Abilities::Static::TriggeredAbilityDoubler)
        .select { |doubler| doubler.doubles_trigger_for?(self, event) }
      doublers.each { |doubler| game.notify!(Events::TriggerDoubled.new(source: doubler.source, permanent: self)) }

      (1 + doublers.size).times do
        ability = trigger_class.new(actor: self, event: event)
        next unless ability.trigger!

        if game.queue_triggers?
          game.queue_trigger!(ability)
        else
          ability.call
        end
      end
    end

    private

    def dispatch_lifecycle_triggers(event)
      return if lost_all_abilities?
      return unless event.respond_to?(:permanent) && event.permanent == self

      lifecycle_triggers_for(event).select { ability_level_reached?(_1) }.each do |trigger_class|
        perform_trigger!(trigger_class, event)
      end
    end

    def lifecycle_triggers_for(event)
      case event
      when Events::EnteredTheBattlefield then face.etb_triggers + (evoked? ? [TriggeredAbility::EvokeSacrifice] : [])
      when Events::LeftTheBattlefield     then face.ltb_triggers
      when Events::CreatureDied           then face.death_triggers + (has_keyword?(Keywords::PERSIST) ? [TriggeredAbility::Persist] : []) + (has_keyword?(Keywords::UNDYING) ? [TriggeredAbility::Undying] : []) + (has_keyword?(Keywords::AFTERLIFE) ? [TriggeredAbility::Afterlife] : [])
      when Events::CreatureAttacked       then has_keyword?(Keywords::MENTOR) ? [TriggeredAbility::Mentor] : []
      else []
      end
    end

    def refresh_room_abilities!
      @activated_abilities = card.activated_abilities
      @state_triggered_abilities = nil
      apply_continuous_effects!
    end

    def dispatch_event_handlers(event)
      # Impending's counter removal is a rule of the cast, not an ability of the card.
      perform_trigger!(TriggeredAbility::ImpendingCounterRemoval, event) if impending? && event.is_a?(Events::BeginningOfEndStep)
      return if lost_all_abilities?

      # A copy has the copied card's handlers plus only the "except it has ..." handlers of its own card.
      handler_sources = copied_card && copied_card != face ? [copied_card.event_handlers, face.copy_exception_handlers] : [face.event_handlers]
      handler_classes = handler_sources.flat_map { |handlers| Array(handlers[event.class]) }.uniq.select { ability_level_reached?(_1) }
      handler_classes += Array(granted_triggers[event.class])
      handler_classes += [Counters::Exalted::Trigger] if event.is_a?(Events::FinalAttackersDeclared) && (counters.of_type(Counters::Exalted).any? || has_keyword?(Keywords::EXALTED))
      handler_classes += [TriggeredAbility::BattleCry] if event.is_a?(Events::CreatureAttacked) && has_keyword?(Keywords::BATTLE_CRY)
      handler_classes += [TriggeredAbility::Bushido] if event.is_a?(Events::CreatureBlocked) && has_keyword?(Keywords::Bushido)
      handler_classes.each do |handler_class|
        logger.debug "EVENT HANDLER: #{self} handling #{event}"
        perform_trigger!(handler_class, event)
      end
    end

    def remove_until_eot_protections!
      until_eot_protections = protections.select(&:until_eot?)
      until_eot_protections.each do |protection|
        protections.delete(protection)
      end
    end

    def expire_control_change_effects!
      return if control_change_effects.empty?

      expiring, remaining = control_change_effects.partition(&:until_eot?)
      @control_change_effects = remaining
      return if expiring.empty?

      self.controller = remaining.max_by(&:timestamp)&.controller || expiring.min_by(&:timestamp).previous_controller
    end

    def remove_until_eot_modifiers!
      until_eot_modifiers = modifiers.select(&:until_eot?)
      until_eot_modifiers.each { |modifier| modifiers.delete(modifier) }
    end

    # Triggered abilities granted until end of turn are ordinary triggered abilities (rule 603): `should_perform?` is
    # checked now, and the ability is queued for the stack like a printed trigger (`perform_trigger!`).
    def dispatch_turn_triggers(event)
      Array(@turn_triggers[event.class]).each do |handler_class|
        perform_trigger!(handler_class, event)
      end
    end
  end
end
