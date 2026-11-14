module Magic
  module Tokens
    # "{1}, {T}, Sacrifice this token: Put a +1/+1 counter on target creature. Activate only as a sorcery."
    Mutagen = Token.create("Mutagen") do
      type T::Artifact, "Mutagen"
      power 0
      toughness 0

      def activated_abilities = [self.class::Grow]
    end

    Mutagen.const_set(:Grow, Class.new(ActivatedAbility) do
      costs "{1}, {T}, Sacrifice {this}"
      activate_only_as_sorcery

      def target_choices = battlefield.creatures

      def resolve!(target:)
        add_counter("+1/+1", to: target)
      end
    end)
  end
end
