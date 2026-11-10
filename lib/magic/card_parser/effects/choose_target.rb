# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose target spell." / "Choose target creature or planeswalker." A sentence that only picks the target
      # later sentences refer to ("that permanent", "that spell"); it does nothing itself.
      class ChooseTarget < Data.define(:kind)
        include Effect

        KINDS = {
          "spell" => CounterSpell.new(types: [], mana_value: nil).target_choices,
          "creature or planeswalker" => "(battlefield.creatures + battlefield.planeswalkers)"
        }.freeze
        LINE = /\AChoose target (?<kind>#{KINDS.keys.join('|')})\.?\z/i

        def self.parse(text)
          new(kind: $~[:kind].downcase) if LINE.match(text)
        end

        def target_choices = KINDS.fetch(kind)
        def resolve_call = "nil"
      end
    end
  end
end
