module Magic
  module Tokens
    # "{1}, {T}, Sacrifice this artifact: Target creature you control explores. Activate only as a sorcery."
    Map = Token.create("Map") do
      type T::Artifact, "Map"
      power 0
      toughness 0

      def activated_abilities = [self.class::Explore]
    end

    Map.const_set(:Explore, Class.new(ActivatedAbility) do
      costs "{1}, {T}, Sacrifice {this}"
      activate_only_as_sorcery

      def target_choices = battlefield.controlled_by(controller).creatures

      def resolve!(target:)
        Choice::Explore.add(game:, actor: target)
      end
    end)
  end
end
