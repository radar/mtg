module Magic
  module Permanents
    module Modifications
      class TextChange < ContinuousEffect
        layer 3
        attr_reader :replacement

        def initialize(from:, to:, **args)
          @replacement = Abilities::Static::TextChange.words(from, to)
          super(**args)
        end
      end
    end
  end
end
