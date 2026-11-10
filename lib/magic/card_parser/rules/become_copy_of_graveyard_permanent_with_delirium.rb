# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{2}{G}{G}: ~ becomes a copy of target permanent card in your graveyard until end of turn. Activate only if there
      # are four or more card types among cards in your graveyard." (Shifting Woodland) -> an activated ability that
      # targets a permanent card in the controller's graveyard and calls `become_copy_until_eot!`. The four-types check is
      # the engine's `delirium?`.
      class BecomeCopyOfGraveyardPermanentWithDelirium < Data.define(:cost)
        include Rule

        LINE = /\A(?<cost>(?:\{[WUBRG\d]\})+): ~ becomes a copy of target permanent card in your graveyard until end of turn\. Activate only if there are four or more card types among cards in your graveyard\.?\z/

        def self.parse(line)
          m = LINE.match(line)
          new(cost: m[:cost]) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :activated_abilities
        def class_base_name = "CopyAbility"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::ActivatedAbility
              costs "#{cost}"

              def requirements_met? = controller.graveyard.delirium?

              def target_choices
                controller.graveyard.cards.select do |card|
                  card.creature? || card.artifact? || card.enchantment? || card.land? || card.planeswalker?
                end
              end

              def resolve!(target:)
                source.become_copy_until_eot!(target)
              end
            end
          RUBY
        end
      end
    end
  end
end
