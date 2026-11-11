# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile ~." as the last sentence of an instant or sorcery (Morningtide's Light): the spell goes to exile
      # instead of the graveyard as it finishes resolving (`Card#exile_once!`). Only meaningful on a spell; used
      # from a permanent's ability it raises NoMethodError rather than silently doing something else.
      class ExileThisSpell
        include Effect

        LINE = /\AExile ~\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call = "#{THIS}.exile_once!"
      end
    end
  end
end
