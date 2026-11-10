# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Search your library for a card, exile it face down, then shuffle." (The Creation of Avacyn, chapter I). A
      # `Choice::SearchLibrary` exiles the chosen card and remembers it in the permanent's `state[:face_down_exiled_card]`
      # for later chapters. The engine has no hidden-information layer, so "face down" only means nothing reads it.
      class SearchExileFaceDown < Data.define
        include Effect

        LINE = /\ASearch your library for a card, exile it face down, then shuffle\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class ExileFaceDownChoice < Magic::Choice::SearchLibrary
              def initialize(actor:)
                super(actor: actor, filter: ->(_card) { true }, to_zone: :exile, prompt: "Search your library for a card. Exile it face down.")
              end

              def resolve!(targets:)
                card = targets.first
                if card
                  card.exile!
                  actor.state[:face_down_exiled_card] = card
                end
                chooser.shuffle!
                targets
              end

              normalize_targets :resolve!
            end
          RUBY
        end

        def resolve_call = "game.add_choice(ExileFaceDownChoice.new(actor: #{THIS}))"
      end
    end
  end
end
