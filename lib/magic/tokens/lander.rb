module Magic
  module Tokens
    # "{2}, {T}, Sacrifice this token: Search your library for a basic land card, put it onto the battlefield tapped,
    # then shuffle."
    Lander = Token.create("Lander") do
      type T::Artifact, "Lander"
      power 0
      toughness 0

      def activated_abilities = [self.class::FetchLand]
    end

    Lander.const_set(:FetchLand, Class.new(ActivatedAbility) do
      costs "{2}, {T}, Sacrifice {this}"

      def resolve!
        game.search_library(source, find: :basic_lands, to: :battlefield, tapped: true)
      end
    end)
  end
end
