# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Pay X {E}, Sacrifice a creature, Return ~ to its owner's hand: Return target creature card with mana value X from
      # your graveyard to the battlefield. Activate only as a sorcery." (Chthonian Nightmare) -> a sorcery-speed ability
      # whose X is the energy paid; the target is checked against X when the ability resolves.
      class PayEnergyXReanimate < Data.define
        include Rule

        LINE = /\APay X \{E\}, Sacrifice a creature, Return ~ to its owner's hand: Return target creature card with mana value X from your graveyard to the battlefield\. Activate only as a sorcery\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :activated_abilities
        def class_base_name = "ReanimateAbility"

        def class_source(name)
          <<~RUBY
            class #{name} < ActivatedAbility
              costs "Pay X {E}, Sacrifice a creature, Return {this} to its owner's hand"
              activate_only_as_sorcery

              def single_target? = true

              def target_choices = controller.graveyard.cards.select(&:creature?)

              def resolve!(target:, x:)
                return unless target.zone == controller.graveyard && target.mana_value == x

                Permanent.put_onto_battlefield(game: game, card: target, from_zone: target.zone, controller: controller)
              end
            end
          RUBY
        end
      end
    end
  end
end
