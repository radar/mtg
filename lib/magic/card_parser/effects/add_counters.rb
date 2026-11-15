# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Put a +1/+1 counter on target creature." / "Put two +1/+1 counters on
      # each creature you control." / "Put a +1/+1 counter on ~." / "Put a quest counter
      # on ~." / "Put a stun counter on target creature." (any counter type
      # Magic::Counters knows can go on a target or ~ -- self was once the only place a
      # non-+1/+1-or--1/-1 counter type was allowed; loosened for "stun", which the same
      # way real cards print it).
      #
      # Several kinds at once ("Put two +1/+1 counters and a reach counter on target creature.",
      # "a flying counter, a deathtouch counter, and a lifelink counter") are one effect with
      # several `counters` ([amount, type] pairs), each added in turn.
      class AddCounters < Data.define(:counters, :who, :targets, :optional, :earlier)
        include Effect

        # "each [other] [<Type>] creature [you control / an opponent controls / each opponent controls]"
        EACH_CONTROLLERS = {
          nil => "battlefield",
          "you control" => "battlefield.controlled_by(controller)",
          "an opponent controls" => "battlefield.not_controlled_by(controller)",
          "each opponent controls" => "battlefield.not_controlled_by(controller)"
        }.freeze
        EACH = /each (?<other>other )?(?<colorless>colorless )?(?:(?<etype>(?-i:#{PermanentTarget::CREATURE_TYPES}))(?: creature)?|creature)(?: (?<ewho>#{EACH_CONTROLLERS.keys.compact.join('|')}))?/

        # The target alternative is PermanentTarget::REFERENCE (not just PATTERN), so
        # "put a counter on it" ("it" = whatever an earlier effect in the same ability
        # targeted, e.g. "Tap target creature. Put a stun counter on it.") works too, via
        # #earlier_target? -- see PermanentTarget::Reference. "... for each <Count>" scales
        # the amount.
        ITEM = %r{(?:\d+|\w+) (?:[+-]1/[+-]1|first strike|double strike|[a-z]+) counters?}i
        ITEM_PARTS = %r{\A(?<amount>\d+|\w+) (?<type>[+-]1/[+-]1|first strike|double strike|[a-z]+) counters?\z}i
        LIST = /#{ITEM}(?:, #{ITEM})*(?:,? and #{ITEM})?/
        # "the entering creature" is what Rules::Trigger rewrites "that creature" to for "Whenever
        # another creature you control enters": `event.permanent`. "the damaging creature" is what it rewrites "it" to
        # for "Whenever a creature you control deals combat damage ...": `event.source`.
        LINE = %r{\APut (?<list>#{LIST}) on (?:(?<self>~)|(?<entering>the entering creature)|(?<damaging>the damaging creature)|(?<player_creatures>each creature target player controls)|(?<each>each (?!of )[^.]+?)|(?<them>each of them)|#{PermanentTarget::REFERENCE})(?: for each (?<per>[^.]+?))?\.?\z}i

        # "each tapped creature you control", "each other artifact creature you control", "each creature you control
        # with flying", "each red planeswalker you control": any group PermanentTarget::PATTERN describes as a target,
        # read without "target". Also "... with a +1/+1 counter on it" (a filter on the group) and "your opponents
        # control" (= "an opponent controls" in a two-player game).
        WITH_COUNTER = %r{ with an? (?<counter>[+-]1/[+-]1|[a-z]+) counter on it\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          items = m[:list].split(/,? and |, /).map { ITEM_PARTS.match(_1) }
          return if m[:per] && items.size > 1

          # +1/+1 and -1/-1 counters only mean something on creatures; a named counter can go on any permanent.
          pt_counters = items.any? { _1[:type].match?(%r{\A[+-]1/[+-]1\z}) }
          return if m[:kind] && !PermanentTarget.creature?(m) && pt_counters
          if m[:each]
            group, creatures = group_targets(m[:each])
            return if group.nil? || (pt_counters && !creatures)
          end

          items.each { Magic::Counters[_1[:type].downcase] } # raises for an unknown counter type
          counters = items.map { [Number.parse(_1[:amount]), _1[:type]] }
          if m[:per]
            return unless (count = Count.parse(m[:per], this: THIS))

            counters = [["#{counters.first.first} * #{count}", counters.first.last]]
          end

          who, targets, optional, earlier = if m[:self] then [:self, nil, false, false]
                                             elsif m[:entering] then [:entering, nil, false, false]
                                             elsif m[:damaging] then [:damaging, nil, false, false]
                                             elsif m[:them] then [:them, nil, false, true]
                                             elsif m[:player_creatures] then [:player_creatures, "game.players", false, false]
                                             elsif m[:each] then [:each, group, false, false]
                                             # "put a +1/+1 counter on enchanted creature" (Ordeal of Nylea): no target.
                                             elsif m[:attached] then [:attached, "#{THIS}.attached_to", false, false]
                                             else
                                               reference = PermanentTarget.reference(m)
                                               [:target, reference.choices, reference.optional, reference.earlier_target?]
                                             end
          new(counters:, who:, targets:, optional:, earlier:)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        def self.each_targets(match)
          creatures = "#{EACH_CONTROLLERS.fetch(match[:ewho]&.downcase)}.creatures"
          creatures += ".by_any_type(#{match[:etype].inspect})" if match[:etype]
          creatures += ".select(&:colorless?)" if match[:colorless]
          match[:other] ? "(#{creatures} - [#{THIS}])" : creatures
        end

        # "each <group>" -> [Ruby for the permanents, whether they're all creatures], or nil.
        def self.group_targets(text)
          if (m = /\A#{EACH}\z/i.match(text))
            return [each_targets(m), true]
          end

          group = text.delete_prefix("each ").sub(/ (?:your opponents|each opponent) controls?\z/, " an opponent controls")
          filter = ""
          if (c = WITH_COUNTER.match(group))
            counter = Magic::Counters[c[:counter].downcase].name.split("::").last
            filter = ".select { _1.counters.of_type(Counters::#{counter}).any? }"
            group = c.pre_match
          end
          other = group.start_with?("other ")
          group = group.delete_prefix("other ")
          return unless (m = /\A#{PermanentTarget::PATTERN}\z/.match("#{'another ' if other}target #{group}")) && !m[:up_to]

          [PermanentTarget.choices(m) + filter, PermanentTarget.creature?(m)]
        end

        def target_choices = %i[target player_creatures].include?(who) ? targets : nil
        def optional_target? = optional
        def earlier_target? = earlier

        def resolve_call
          case who
          when :self then add(THIS)
          when :entering then add("event.permanent")
          when :damaging then add("event.source")
          when :each then "#{targets}.each { #{add('_1')} }"
          when :player_creatures then "target.creatures.each { #{add('_1')} }"
          when :attached then "if #{targets}\n#{add(targets).lines.map { "  #{_1}" }.join}\nend"
          when :them then "targets.each { #{add('_1')} }" # every target of an earlier "up to N target" effect
          else
            # "up to one target ... Put a counter on that creature": nothing was chosen, so nothing to put it on.
            earlier ? "if target\n#{add('target').lines.map { "  #{_1}" }.join}\nend" : add("target")
          end
        end

        private

        def add(target)
          counters.map { |amount, type| "add_counter #{type.inspect}, to: #{target}, amount: #{amount}" }.join("\n")
        end
      end
    end
  end
end
