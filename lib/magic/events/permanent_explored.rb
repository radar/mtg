module Magic
  module Events
    # A permanent has explored (rule 701.44b: after the whole process, even if parts of it were impossible).
    class PermanentExplored
      attr_reader :permanent

      def initialize(permanent:)
        @permanent = permanent
      end
    end
  end
end
