# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile target creature." / "Exile target enchantment an opponent controls."
      # "Exile target nonland permanent. You may cast that card for as long as it remains exiled, and you may spend
      # colorless mana as though it were mana of any color to cast that spell." (Abstruse Appropriation) is rewritten by
      # EffectList to one sentence ending ", castable while exiled with any mana".
      class ExileTarget < Data.define(:targets, :optional, :castable)
        include Effect

        def initialize(targets:, optional: false, castable: false) = super

        LINE = /\AExile #{PermanentTarget::PATTERN}(?<castable>, castable while exiled with any mana)?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(targets: PermanentTarget.choices($~), optional: PermanentTarget.optional?($~), castable: !$~[:castable].nil?)
        end

        def target_choices = targets
        def optional_target? = optional

        def resolve_call
          return "exile_target target" unless castable

          "exiled = target.card\nexile_target target\ngame.play_permissions.grant_while_exiled(card: exiled, player: controller, any_mana: true) unless target.token?"
        end
      end
    end
  end
end
