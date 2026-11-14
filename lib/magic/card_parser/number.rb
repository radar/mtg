# frozen_string_literal: true

module Magic
  class CardParser
    module Number
      WORDS = %w[zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty].freeze
      # "Remove fifty charge counters from ~" (Fire Nation Turret).
      TENS = { "thirty" => 30, "forty" => 40, "fifty" => 50, "sixty" => 60, "seventy" => 70, "eighty" => 80, "ninety" => 90 }.freeze

      # "3" => 3, "three" => 3, "a" => 1, and "X" => the Ruby expression for X while inside
      # `with_x` ("... where X is the number of colors among permanents you control").
      def self.parse(text)
        return @x if text == "X" && @x

        text = text.downcase
        return 1 if %w[a an].include?(text)
        return text.to_i if text.match?(/\A\d+\z/)

        WORDS.index(text) || TENS[text] or raise UnsupportedCard, "unknown number: #{text}"
      end

      def self.x_bound? = !@x.nil?

      # Parses with "X" standing for the Ruby expression `expression`.
      def self.with_x(expression)
        previous = @x
        @x = expression
        yield
      ensure
        @x = previous
      end
    end
  end
end
