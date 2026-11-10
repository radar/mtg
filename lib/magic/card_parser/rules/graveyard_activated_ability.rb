# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # An activated ability that works from the graveyard and moves the card itself:
      # "Sacrifice two Eldrazi: Return ~ from your graveyard to your hand." (Eldrazi Ravager).
      # Costs are anything ActivatedAbility understands; `:graveyard_abilities` makes it an
      # instance on the card, like Renew.
      class GraveyardActivatedAbility < Data.define(:costs, :effect_list, :sorcery_speed)
        include Rule

        EFFECT = /\A(?:Return|Put) ~ from your graveyard .+\z/

        def self.parse(line)
          return unless (m = ActivatedAbility.match(line))
          return unless EFFECT.match?(m[:effects])

          effect_list = EffectList.parse(m[:effects]) or return
          new(costs: ActivatedAbility.costs(m[:costs]), effect_list:, sorcery_speed: !m[:sorcery].nil?)
        end

        def kinds = [:creature]
        def hook = :graveyard_abilities
        def class_base_name = "GraveyardAbility"

        def class_source(name)
          body = ["costs #{costs.inspect}\n", "activate_from_graveyard#{'_as_sorcery' if sorcery_speed}\n", effect_list.spell_source(this: "source")]
          "class #{name} < Magic::ActivatedAbility\n#{body.join("\n").gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
