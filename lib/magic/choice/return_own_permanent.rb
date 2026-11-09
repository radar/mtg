module Magic
  class Choice
    # "Return a creature you control to its owner's hand." Not targeted, and not optional: skipping the
    # choice returns the actor itself if it qualifies, otherwise the first candidate.
    class ReturnOwnPermanent < Magic::Choice::Targeted
      attr_reader :type

      def initialize(actor:, type: "Creature", **args)
        @type = type
        super(actor:, **args)
      end

      def targets? = false

      def choices = battlefield.controlled_by(controller).select { _1.type?(type) }

      def choice_amount = 1

      def prompt = "Return #{type.downcase =~ /\A[aeiou]/ ? 'an' : 'a'} #{type.downcase} you control to its owner's hand."

      def resolve!(target:)
        bounce(target)
      end

      def decline!
        # The actor may have left the battlefield in response; never pull it back from another zone.
        options = choices
        bounce(options.include?(actor) ? actor : options.first) if options.any?
      end
    end
  end
end
