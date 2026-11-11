# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "exile it from their graveyard with a stash counter on it." (Tinybones, Bauble Burglar, after "Whenever an
      # opponent discards a card"): "it" is the discarded card (`event.card`), exiled only if still in a graveyard.
      # The counter is `Card#stash_counter`, which `Rules::PlayStashedCards` reads.
      class ExileDiscardedWithStashCounter < Data.define
        include Effect

        LINE = /\A[Ee]xile it from their graveyard with a stash counter on it\.?\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "card = event.card\nif card.zone&.graveyard?\n  card.exile!\n  card.stash_counter = true\nend"
        end
      end
    end
  end
end
