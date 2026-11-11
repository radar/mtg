# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ enters with two +1/+1 counters on it." / "~ enters with three time
      # counters on it." (older: "enters the battlefield with") / "~ enters with X +1/+1
      # counters on it, where X is the greatest power among other creatures you control."
      # (a count: the amount is Ruby, worked out as the card enters).
      #
      # "~ enters with a divinity counter on it if you cast it from your hand." adds the counter only for a
      # spell cast from the hand (`if_cast_from_hand: true`; Myojin of Night's Reach).
      #
      # "~ enters with a +1/+1 counter on it if you attacked this turn." (raid, Goblin Boarders): any other "if
      # <condition>" `Condition` knows, checked as it enters (`condition`).
      class EntersWithCounters < Data.define(:amount, :counter_type, :cast_from_hand, :condition)
        include Rule

        LINE = %r{\A~ enters(?: the battlefield)? with (?<amount>a number of|\d+|\w+) (?<type>[\w+/-]+) counters? on it(?:, where X is (?<where>[^.]+)| equal to (?<equal>[^.]+))?(?:(?<hand> if you cast it from your hand)|(?<cast> if you cast it)| if (?<if>[^.]+))?\.?\z}

        # "~ enters with eight revival counters on it if you cast it." (Nine-Lives Familiar): `cast_from_hand: :any`
        # renders `if_cast: true` (cast from any zone).
        def initialize(amount:, counter_type:, cast_from_hand: false, condition: nil) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          type = m[:type].downcase
          Magic::Counters[type]
          if m[:if]
            return if m[:where] || m[:equal] || m[:amount] == "X"
            return unless (condition = Condition.parse(m[:if]))

            # A card being cast may have no controller yet: the local `controller` stands in for it.
            condition = condition.gsub(/\bsource\b/, "self").gsub(/\battacked_this_turn\?(?!\()/, "attacked_this_turn?(by: controller)")
            return new(amount: Number.parse(m[:amount]), counter_type: type, condition:)
          end
          if m[:where]
            return unless m[:amount] == "X" && (count = Count.parse(m[:where], this: "self"))

            return new(amount: count, counter_type: type)
          end
          return new(amount: :x, counter_type: type) if m[:amount] == "X"
          if m[:equal]
            return unless m[:amount] == "a number of" && (count = Count.parse(m[:equal], this: "self"))

            return new(amount: count, counter_type: type)
          end

          new(amount: Number.parse(m[:amount]), counter_type: type, cast_from_hand: m[:cast] ? :any : !m[:hand].nil?)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        # +1/+1 counters only mean something on creatures.
        def kinds = counter_type == "+1/+1" ? %i[creature] : PERMANENT_KINDS

        def body_source
          return "def entering_counters_for_x(x) = { #{counter_type.inspect} => x }\n" if amount == :x
          if condition
            return "def entering_counters\n  controller = self.controller || owner\n  " \
                   "(#{condition}) ? { #{counter_type.inspect} => #{amount} } : {}\nend\n"
          end
          if amount.is_a?(Integer)
            option = { any: ", if_cast: true", true => ", if_cast_from_hand: true" }[cast_from_hand]
            return "enters_with_counters #{counter_type.inspect}, #{amount}#{option}\n"
          end

          # A card in hand has no controller yet; the one casting it is the owner (or its controller on the stack).
          "def entering_counters\n  controller = self.controller || owner\n  { #{counter_type.inspect} => #{amount} }\nend\n"
        end
      end
    end
  end
end
