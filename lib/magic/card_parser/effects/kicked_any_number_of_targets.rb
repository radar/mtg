# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control gains indestructible until end of turn. If ~ was kicked, instead any number of
      # target creatures you control gain indestructible until end of turn." (Divine Resilience). Both sentences are
      # one effect, since the kicker decides how many targets the spell has: the single-target sentence is a `Pump`,
      # and the kicked one must be the same pump in the plural. The spell takes `targeting(*creatures)` and resolves
      # with `resolve!(targets:)`; `target_count_illegal_reason` (checked by `Actions::Cast#illegal_reason`) allows
      # exactly one target unkicked and any number (zero too, rule 601.2c) kicked.
      class KickedAnyNumberOfTargets < Data.define(:pump)
        include Effect

        LINE = /\A(?<single>Target [^.]+)\. If ~ was kicked, instead any number of target (?<plural>[^.]+?)\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          pump = Pump.parse("#{m[:single]}.") or return
          return unless pump.who == :target && pump.reference.choices && !pump.reference.optional && pump.per.nil?

          plural = Pump.parse("Target #{singular(m[:plural])}.") or return
          new(pump:) if plural == pump
        end

        # "creatures you control gain indestructible" -> "creature you control gains indestructible"
        def self.singular(text)
          text.sub(/\Acreatures\b/i, "creature").sub(/ (gain|get)( |\z)/i) { " #{$1}s#{$2}" }
        end

        def target_choices = pump.target_choices
        def optional_target? = true
        def targets_as_list? = true

        def definitions
          <<~RUBY
            def distinct_targets? = true

            def target_count_illegal_reason(count, kicked:)
              return if kicked || count == 1

              "\#{name} needs exactly one target unless it was kicked"
            end
          RUBY
        end

        def resolve_call
          lines = pump.resolve_call.gsub(/\btarget\b/, "creature").lines.map(&:chomp)
          return "targets.each { |creature| #{lines.first} }" if lines.one?

          "targets.each do |creature|\n#{lines.map { "  #{_1}" }.join("\n")}\nend"
        end
      end
    end
  end
end
