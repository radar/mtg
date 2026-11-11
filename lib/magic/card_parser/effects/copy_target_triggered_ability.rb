# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Copy target triggered ability you control. You may choose new targets for the copy." (Kirol, Attentive
      # First-Year.) The target is one of the controller's triggered abilities on the stack; a trigger that targets on
      # resolution chooses again for the copy (`TriggeredAbility#copy_and_call!`).
      class CopyTargetTriggeredAbility < Data.define
        include Effect

        LINE = /\ACopy target triggered ability you control\. You may choose new targets for the copy\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices
          "game.stack.abilities.select { _1.is_a?(Magic::TriggeredAbility) && _1.controller == controller }"
        end

        def resolve_call = "target.copy_and_call!"
      end
    end
  end
end
