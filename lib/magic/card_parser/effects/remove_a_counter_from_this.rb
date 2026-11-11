# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may remove a counter from ~. When you do, ...": a counter of any type. The "may" is the choice itself
      # (Choice::RemoveCounterFromSource), and the "When you do" effects run once a counter is removed (see
      # EffectList). Only offered when ~ has a counter. Like PayLife.
      class RemoveACounterFromThis
        include Effect

        LINE = /\ARemove a counter from ~\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::RemoveCounterFromSource"
        def choice_class_name = "RemoveCounterChoice"
        def choice_args = nil
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}).can_pay?"
      end
    end
  end
end
