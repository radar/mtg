module Magic
  # Permissions to play cards from exile that outlast whatever granted them ("Until the
  # end of your next turn, you may play that card", from a resolved spell). Checked by
  # Action#in_permitted_zone? alongside static abilities.
  class PlayPermissions
    # Lasts through the end of the player's next turn: their next one after this, if
    # it's their turn now.
    # `this_turn` permissions ("you may cast the exiled cards this turn") end with the turn
    # they were granted on instead.
    # `graveyard`: the card is castable from the graveyard (Zul Ashur) rather than from exile.
    # `forever`: lasts for as long as the card stays in exile (Thranduil's Decree).
    # `any_mana`: mana of any type can be spent to cast it.
    # `pay_life`: casting it pays life equal to its mana value rather than its mana cost (Inside Information).
    # `requires_type`: only while the player controls a permanent of that type (Flameshape: "if you control a Wizard").
    # `linked_to`: a permanent that remembers its latest exiled card in `state[:linked_exile]`; the permission only holds
    # while that is still this card ("until you exile another card with this artifact").
    # `while_controlling`: a permanent the player must still control ("for as long as you control ~", Taster of Wares).
    Permission = Data.define(:zone_version, :card, :player, :granted_on_turn, :this_turn, :free, :graveyard, :forever, :any_mana, :pay_life, :requires_type, :linked_to, :while_controlling) do
      def initialize(zone_version: nil, graveyard: false, forever: false, any_mana: false, pay_life: false, requires_type: nil, linked_to: nil, while_controlling: nil, **args)
        super(zone_version: zone_version || args.fetch(:card).zone_version, graveyard:, forever:, any_mana:, pay_life:, requires_type:, linked_to:, while_controlling:, **args)
      end

      def permits?(game, card, player)
        card.equal?(self.card) && card.zone_version == zone_version && player == self.player && (graveyard ? card.zone&.graveyard? : card.zone&.exile?) &&
          !expired?(game) && requirement_met?(game)
      end

      def requirement_met?(game)
        (requires_type.nil? || game.battlefield.controlled_by(player).any? { _1.type?(requires_type) }) &&
          (linked_to.nil? || linked_to.state[:linked_exile].equal?(card)) &&
          (while_controlling.nil? || game.battlefield.controlled_by(player).any? { _1.equal?(while_controlling) || _1.card.equal?(while_controlling) })
      end

      def expired?(game)
        return false if forever
        return game.current_turn.number > granted_on_turn if this_turn

        game.turns.any? do |turn|
          turn.active_player == player && turn.number > granted_on_turn && turn.number < game.current_turn.number
        end
      end
    end

    def expire_turn_effects!
      turn = @game.current_turn
      @permissions.reject! do |permission|
        permission.this_turn || (!permission.forever && turn.active_player == permission.player &&
          turn.number > permission.granted_on_turn)
      end
    end

    def initialize(game)
      @game = game
      @permissions = []
    end

    # `any_mana: true`: "mana of any type can be spent to cast it" (Bloodsoaked Insight).
    def grant_until_end_of_next_turn(card:, player:, any_mana: false)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: false, any_mana:)
    end

    # "You may cast that card without paying its mana cost for as long as it remains exiled."
    def grant_free_while_exiled(card:, player:)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: true, forever: true)
    end

    # "For as long as it remains exiled, you may play it if you control a <type>" (Flameshape).
    def grant_while_exiled_if_controlling(card:, player:, type:)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: false, forever: true, requires_type: type)
    end

    # "You may cast it for as long as you control ~, and mana of any type can be spent to cast that spell."
    def grant_while_controlling(card:, player:, permanent:, any_mana: false)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: false, forever: true, any_mana:, while_controlling: permanent)
    end

    # "Exile the top card of your library. You may play it until you exile another card with this artifact": remembers
    # `card` on `permanent`, which ends the permission for whatever card it remembered before.
    def grant_until_another_exiled_with(card:, player:, permanent:)
      permanent.state[:linked_exile] = card
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: false, forever: true, linked_to: permanent)
    end

    # `free: true`: "you may cast it without paying its mana cost" (Dream Harvest).
    # `from_graveyard: true`: "you may cast target Zombie card from your graveyard this turn" (Zul Ashur).
    def grant_until_end_of_turn(card:, player:, free: false, from_graveyard: false)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: true, free:, graveyard: from_graveyard)
    end

    # "You may cast that card for as long as it remains exiled, and mana of any type can be spent to cast it."
    def grant_while_exiled(card:, player:, any_mana: false)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: false, free: false, forever: true, any_mana:)
    end

    # Whether a permission lets `player` spend mana of any type to cast `card`.
    def any_mana?(card, player)
      @permissions.any? { _1.any_mana && _1.permits?(@game, card, player) }
    end

    # "Until your next end step, you may play those cards": through this turn when it's your turn
    # now, else through your next turn.
    def grant_until_next_end_step(card:, player:)
      if @game.current_turn.active_player == player
        grant_until_end_of_turn(card:, player:)
      else
        grant_until_end_of_next_turn(card:, player:)
      end
    end

    # "You may play those cards this turn. If you cast a spell this way, pay life equal to its mana value rather
    # than pay its mana cost."
    def grant_until_end_of_turn_paying_life(card:, player:)
      @permissions << Permission.new(card:, player:, granted_on_turn: @game.current_turn.number, this_turn: true, free: false, pay_life: true)
    end

    # Whether casting `card` under a permission pays life instead of mana.
    def pay_life?(card, player)
      @permissions.reject! { _1.expired?(@game) }
      @permissions.any? { _1.pay_life && _1.permits?(@game, card, player) }
    end

    # Whether a permission lets `player` cast `card` without paying its mana cost.
    def free_cast?(card, player)
      @permissions.reject! { _1.expired?(@game) }
      @permissions.any? { _1.free && _1.permits?(@game, card, player) }
    end

    def permits?(card, player)
      @permissions.reject! { _1.expired?(@game) }
      @permissions.any? { _1.permits?(@game, card, player) }
    end
  end
end
