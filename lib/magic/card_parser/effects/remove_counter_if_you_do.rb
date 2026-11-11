# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "remove a bait counter from ~. If you do, create a 1/1 blue Fish creature token." (Fishing Pole): the plain
      # effects after "If you do" run only if ~ had such a counter to remove.
      class RemoveCounterIfYouDo < Data.define(:counter, :effects)
        include Effect

        LINE = %r{\A[Rr]emove an? (?<counter>[\w+/-]+) counter from ~\. If you do, (?<rest>.+?)\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
          list = EffectList.parse(m[:rest]) or return
          return unless list.effects.all? { ConditionalEffect.plain?(_1) }

          new(counter:, effects: list.effects)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        def definitions = effects.filter_map(&:definitions).uniq.join("\n").then { _1.empty? ? nil : _1 }

        def resolve_call
          body = effects.map(&:resolve_call).join("\n").lines.map { "  #{_1.chomp}\n" }.join
          "if #{THIS}.counters.of_type(#{counter}).any?\n  remove_counters #{counter}, from: #{THIS}\n#{body}end"
        end
      end
    end
  end
end
