module Magic
  module Actions
    class Cast
      # Pays the card's alternative_cost instead of its mana cost. A card whose alternative cost has a condition
      # ("... if there are thirteen or more creatures on the battlefield", Blasphemous Edict) answers
      # `alternative_cost_unavailable_reason(player)` with why it can't be used now, or nil.
      class Alternative < Cast
        private

        def base_cost = card.alternative_cost

        def plain_cost? = false

        def cost_mode_illegal_reason
          return unless card.respond_to?(:alternative_cost_unavailable_reason)

          card.alternative_cost_unavailable_reason(player)
        end
      end
    end
  end
end
