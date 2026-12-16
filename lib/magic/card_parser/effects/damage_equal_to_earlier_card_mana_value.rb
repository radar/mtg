# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ deals damage equal to that card's mana value to up to one target creature or planeswalker." after "Return target
      # artifact or creature card from your graveyard to your hand." (Pyretic Rebirth). A second target of a multi-target
      # spell, so it reads the earlier target by index (`targets[0]`); the spell may be cast with just the first target
      # ("up to one"), and then no damage is dealt.
      class DamageEqualToEarlierCardManaValue < Data.define(:targets)
        include Effect

        LINE = /\A(?:~|It) deals damage equal to that card's mana value to up to one target (?<targets>creature or planeswalker)\.?\z/i

        def self.parse(text)
          new(targets: $~[:targets].downcase) if LINE.match(text)
        end

        def target_choices = "battlefield.creatures + battlefield.planeswalkers"

        def resolve_call = "deal_damage(targets[0].mana_value, to: target) if targets[0] && target"
      end
    end
  end
end
