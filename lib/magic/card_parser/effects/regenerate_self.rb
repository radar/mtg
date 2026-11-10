# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Regenerate ~." / "Regenerate it." (in an ability of ~): adds a regeneration shield.
      class RegenerateSelf < Data.define
        include Effect

        LINE = /\ARegenerate (?:~|it)\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "#{THIS}.regenerate!"
      end
    end
  end
end
