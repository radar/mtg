# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Umbra armor": if the enchanted permanent would be destroyed, instead remove all damage from it and
      # destroy this Aura. The engine asks the Aura card `umbra_armor?`.
      class UmbraArmor < Data.define
        include Rule

        LINE = /\AUmbra armor\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS

        def body_source = "def umbra_armor?(_host, _aura) = true\n"
      end
    end
  end
end
