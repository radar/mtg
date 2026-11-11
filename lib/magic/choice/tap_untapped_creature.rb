module Magic
  class Choice
    # "You may tap another untapped creature you control. If you do, ...": accepting
    # (`game.resolve_choice!`, optionally with `tap:` naming which creature, else the first candidate) taps
    # it; declining (`game.skip_choice!`) does nothing. The effects after "If you do" are run by a subclass
    # after `super`, so they never run when declined. Callers add it only when there is a creature to tap
    # (`candidates.any?`).
    class TapUntappedCreature < Magic::Choice::May
      attr_reader :tapped

      def candidates
        chooser.creatures.untapped.reject { _1 == actor }
      end

      def resolve!(tap: nil)
        tap ||= candidates.first
        raise ArgumentError, "can't tap #{tap&.name.inspect}" unless candidates.include?(tap)

        @tapped = tap
        tap.tap!
      end
    end
  end
end
