# frozen_string_literal: true

module Magic
  class CardParser
    # Checks every rules line of a card instead of stopping at the first unsupported one.
    #
    #   report = CardParser::Coverage.check(text)
    #   report.understood   # => ["Flying", ...]
    #   report.unsupported  # => [Line(text: "Cascade", reason: "no rule recognises this line")]
    #   report.supported?   # => true when every line is understood
    #
    # A double-faced card (faces joined by "----") has its lines from both faces.
    class Coverage
      Line = Data.define(:text, :reason)

      class Report
        attr_reader :name, :understood, :unsupported

        def initialize(name:, understood:, unsupported:)
          @name = name
          @understood = understood
          @unsupported = unsupported
        end

        def supported? = unsupported.empty?

        def to_s
          lines = ["#{name}: #{understood.size} understood, #{unsupported.size} unsupported"]
          lines += understood.map { "  ok   #{_1}" }
          lines += unsupported.map { "  FAIL #{_1.text} (#{_1.reason})" }
          lines.join("\n")
        end
      end

      def self.check(text) = new(text).check

      def initialize(text)
        @text = text
      end

      def check
        front, back = @text.split(CardParser::FACE_SEPARATOR, 2)
        faces = [front, back].compact
        short_names = back ? faces.filter_map { CardParser.first_name_of(_1) } : []
        parsers = faces.map { CardParser.new(_1, short_names:) }

        understood = []
        unsupported = []
        parsers.flat_map(&:rules_lines).each do |line|
          parser = parsers.first
          if (reason = failure(parser, line))
            unsupported << Line.new(text: line, reason:)
          else
            understood << line
          end
        end
        Report.new(name: faces.first.strip.lines.first.to_s[/\A[^{\n]+/].to_s.strip, understood:, unsupported:)
      end

      private

      # nil when understood, otherwise why not.
      def failure(parser, line)
        parser.rule_for(line) ? nil : "no rule recognises this line"
      rescue CardParser::ParseError, RuntimeError => e
        e.message
      end
    end
  end
end
