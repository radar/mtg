module Magic
  module Counters
    # 613.7c. Adding a counter refreshes all counters of the same kind.
    class KeywordCounter
      attr_accessor :timestamp

      def initialize
        @timestamp = Permanents::ContinuousEffect.next_timestamp
      end

      def self.keyword = raise(NotImplementedError, "#{name} must define .keyword")

      def keyword = self.class.keyword
      def power_modification = 0
      def toughness_modification = 0
    end
  end
end
