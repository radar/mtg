# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ deals damage equal to the sacrificed artifact's mana value to any target." / "... the sacrificed creature's
      # power ...": the permanent sacrificed to pay the cost is remembered by Costs::Sacrifice as
      # `state[:last_sacrificed]`; its mana value and power are still readable.
      class DamageEqualToSacrificed < Data.define(:stat, :targets)
        include Effect

        STATS = { "power" => "power", "mana value" => "mana_value" }.freeze
        LINE = /\A~ deals damage equal to the sacrificed [\w -]+?'s (?<stat>#{STATS.keys.join('|')}) to (?<targets>#{DealDamage::TARGETS.keys.join('|')})\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(stat: STATS.fetch(m[:stat]), targets: m[:targets])
        end

        def target_choices = DealDamage::TARGETS.fetch(targets)

        def resolve_call
          "deal_damage #{Effect::THIS}.state[:last_sacrificed].#{stat}, to: target, source: #{Effect::THIS}"
        end
      end
    end
  end
end
