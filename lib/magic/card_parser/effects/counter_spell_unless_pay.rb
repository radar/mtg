# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Counter target spell unless its controller pays {2}." / "Counter target spell an opponent controls
      # unless they pay {1}." The spell's controller decides (see Choice::CounterUnlessPay).
      class CounterSpellUnlessPay < Data.define(:types, :opponent, :amount)
        include Effect

        LINE = /\ACounter target (?:(?<types>[\w-]+(?: or [\w-]+)?) )?spell(?<opponent> an opponent controls)? unless (?:its controller|they|that player) pays? \{(?<amount>\d+)\}\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(types: m[:types]&.downcase&.split(" or ") || [], opponent: !m[:opponent].nil?, amount: m[:amount].to_i)
        end

        def target_choices
          spells = CounterSpell.new(types:, mana_value: nil).target_choices
          opponent ? "#{spells}.select { _1.player != controller }" : spells
        end

        def resolve_call = "counter_spell_unless_pay target, generic: #{amount}"
      end
    end
  end
end
