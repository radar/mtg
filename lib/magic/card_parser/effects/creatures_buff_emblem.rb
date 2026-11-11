# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # `You get an emblem with "Creatures you control get +2/+2 and have vigilance, trample, and indestructible."`
      # (Vivien Reid −8): a `Magic::Emblem` with a P/T static ability and a keyword grant over its owner's creatures
      # (either part may be missing: "get +1/+1." / "have flying."). Like `ChosenTypeEmblem` without the type choice.
      class CreaturesBuffEmblem < Data.define(:power, :toughness, :keywords)
        include Effect

        LINE = %r{\AYou get an emblem with "Creatures you control (?:get (?<power>[+-]\d+)/(?<toughness>[+-]\d+)(?: and have (?<keywords>[\w ,]+?))?|have (?<only_keywords>[\w ,]+?))\.?"\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          words = m[:keywords] || m[:only_keywords]
          keywords = words ? (Rules::Keywords.phrase(words) or return) : []
          new(power: m[:power]&.to_i, toughness: m[:toughness]&.to_i, keywords:)
        end

        def definitions
          abilities = []
          parts = []
          if power
            abilities << "Buff"
            parts << <<~RUBY
              class Buff < Abilities::Static::PowerAndToughnessModification
                modify power: #{power}, toughness: #{toughness}

                def applicable_targets = source.controller.creatures
              end
            RUBY
          end
          if keywords.any?
            abilities << "Grants"
            parts << <<~RUBY
              class Grants < Abilities::Static::KeywordGrant
                keyword_grants #{keywords.map { "Magic::Cards::Keywords::#{_1.upcase}" }.join(', ')}

                def applicable_targets = source.controller.creatures
              end
            RUBY
          end
          body = [*parts, "def static_abilities = [#{abilities.join(', ')}]\n"].join("\n").gsub(/^(?=.)/, "  ")
          "class CreaturesEmblem < Magic::Emblem\n#{body}end\n"
        end

        def resolve_call = "game.add_emblem(CreaturesEmblem.new(game: game, owner: controller))"
      end
    end
  end
end
