# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Up to two target players each manifest two cards from their hands. For each card manifested this way, you
      # draw a card." (Kozilek, the Broken Reality). Each chosen player picks two cards from their own hand
      # (`ManifestFromHandChoice`, chooser = that player). The players are picked by a resolution-time choice, since
      # optional targets are only supported on triggered abilities; those cards are manifested (rule 701.40) and the spell's
      # controller draws one card per card manifested. A player with fewer than two cards manifests what they have.
      class ManifestFromHandsThenDraw < Data.define(:max_targets)
        include Effect

        LINE = /\AUp to (?<count>\w+) target players each manifest two cards from their hands\. For each card manifested this way, you draw a card\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(max_targets: Number.parse(m[:count]))
        end

        def definitions
          <<~RUBY
            class ChoosePlayersToManifest < Magic::Choice::Targeted
              def choices = game.players

              def choice_amount = 0..#{max_targets}

              def resolve!(targets:)
                Array(targets).each do |player|
                  choice = ManifestFromHandChoice.new(actor: actor, player: player, drawer: actor.controller)
                  game.add_choice(choice) if choice.choices.any?
                end
              end
            end

            class ManifestFromHandChoice < Magic::Choice::Targeted
              attr_reader :player, :drawer

              def initialize(actor:, player:, drawer:)
                super(actor: actor)
                @player = player
                @drawer = drawer
              end

              def chooser = player

              def choices = player.hand.cards.to_a

              def choice_amount = [2, choices.size].min

              def resolve!(targets:)
                cards = Array(targets).dup
                raise ArgumentError, "Manifest exactly \#{choice_amount} cards" unless cards.size == choice_amount

                cards.each { game.manifest!(_1, controller: player) }
                draw_cards(cards.size, player: drawer)
              end
            end
          RUBY
        end

        def resolve_call
          "game.add_choice(ChoosePlayersToManifest.new(actor: #{THIS}))"
        end
      end
    end
  end
end
