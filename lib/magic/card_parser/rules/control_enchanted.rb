# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You control enchanted permanent." / "... creature." (Confiscate, Control Magic) -> `grants_control_of_enchanted?`,
      # so attaching the Aura gives its controller control of the host (`Permanent#gain_control_while_attached!`) until it
      # stops being attached (`Permanent#attachment_removed!`).
      class ControlEnchanted < Data.define
        include Rule

        LINE = /\AYou control enchanted (?:permanent|creature|artifact|land|planeswalker)\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[aura]
        def body_source = "def grants_control_of_enchanted? = true\n"
      end
    end
  end
end
