# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ explores." / "Target creature you control explores." / "That creature explores." / "It explores, then it
      # explores again." / "Each Merfolk creature you control explores." -> `Choice::Explore` (rule 701.44). "The
      # entering creature" is what Rules::Trigger rewrites "it" / "that creature" to for "Whenever a creature you control
      # enters" (`event.permanent`).
      #
      # Explore may leave a graveyard choice pending, so anything after it in the same ability would happen before the
      # explore finished: `last_only?` makes EffectList refuse that.
      class Explore < Data.define(:who, :reference, :times, :each)
        include Effect

        # Only your own creatures: with two controllers, 701.44d's APNAP order would matter.
        EACH = /each (?<other>other )?(?:(?<etype>(?-i:#{PermanentTarget::CREATURE_TYPES})) )?creature (?<ewho>you control)/
        LINE = /\A(?:(?<self>~)|(?<entering>the entering creature)|#{EACH}|#{PermanentTarget::REFERENCE}) explores(?:(?<again>, then (?:it|that creature) explores again)| (?<times>X|\w+) times)?\.?\z/i

        def initialize(who:, reference: nil, times: 1, each: nil) = super

        def self.parse(text)
          return unless (m = LINE.match(text))
          # Only creatures explore (Map tokens, Seekers' Squire, ...): "target permanent explores" isn't a thing.
          return if m[:kind] && !PermanentTarget.creature?(m)

          # "It explores X times." (Jadelight Spelunker): X is whatever Rules::Trigger bound it to (the X paid).
          return if m[:times] == "X" && !Number.x_bound?

          times = if m[:again] then 2
                  elsif m[:times] then Number.parse(m[:times])
                  else 1
                  end
          # "each ... explores X times" isn't printed anywhere; keep `each` to whole numbers.
          return if m[:ewho] && !times.is_a?(Integer)

          if m[:self] then new(who: :self, times:)
          elsif m[:entering] then new(who: :entering, times:)
          elsif m[:ewho] then new(who: :each, each: each_targets(m), times:)
          else new(who: :reference, reference: PermanentTarget.reference(m), times:)
          end
        end

        def self.each_targets(match)
          creatures = "battlefield.controlled_by(controller).creatures"
          creatures += ".by_any_type(#{match[:etype].inspect})" if match[:etype]
          match[:other] ? "(#{creatures} - [#{THIS}])" : creatures
        end

        def target_choices = reference&.choices
        def earlier_target? = !!reference&.earlier_target?
        def optional_target? = !!reference&.optional
        def last_only? = true

        def resolve_call
          return "Magic::Choice::Explore.each(game: game, actors: #{each}#{".flat_map { [_1] * #{times} }" if times > 1})" if each
          return add(explorer) unless earlier_target?

          # "That creature" after a reanimation is the returned card: the explorer is its permanent. An earlier "up to
          # one" target left unchosen: nothing explores.
          <<~RUBY.chomp
            if (explorer = target.is_a?(Magic::Card) ? battlefield.find { _1.card.equal?(target) } : target)
              #{add('explorer')}
            end
          RUBY
        end

        private

        def explorer
          case who
          when :self then THIS
          when :entering then "event.permanent"
          else reference.object
          end
        end

        def add(actor) = "Magic::Choice::Explore.add(game: game, actor: #{actor}#{", times: #{times}" unless times == 1})"
      end
    end
  end
end
