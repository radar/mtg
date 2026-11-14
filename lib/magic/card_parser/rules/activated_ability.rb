# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{2}{R}, {T}: ~ deals 1 damage to any target." / "{1}, Sacrifice ~: Draw a
      # card. Activate only as a sorcery." / "... Activate only once each turn."
      # Costs are any Costs::Parser understands; the effects are anything EffectList
      # parses, rendered like a spell's.
      #
      # "Activate only if <condition>." (a `Condition`, e.g. "you control five or more lands") becomes
      # `requirements_met?`.
      #
      # "Activate only once." (ever, per permanent) becomes `activate_only_once`.
      class ActivatedAbility < Data.define(:costs, :effect_list, :sorcery_speed, :once_each_turn, :only_if, :once_ever, :less, :less_if)
        include Rule

        # "Remove a counter from ~" (no type named) means -1/-1: the only cards that
        # phrase it this way ("enters with N -1/-1 counters on it", then this ability)
        # have no other counter type to be ambiguous with.
        COST = /(?:\{(?:\d+|[WUBRGC]|[WUBRG]\/[WUBRG]|\d+\/[WUBRG])\})+|\{T\}|Sacrifice ~|Sacrifice six Blood tokens|Sacrifice a creature|Sacrifice another artifact or creature|Sacrifice another creature or enchantment|Sacrifice another creature|Sacrifice a (?:land|token|Treasure|Food)|Sacrifice an? (?:artifact|enchantment)|Sacrifice an? (?:Mountain|Island|Swamp|Forest|Plains)|Sacrifice an? (?!Mountain|Island|Swamp|Forest|Plains|Room|Snail)[A-Z][\w-]*|Discard another card named ~|Return an? [A-Z][\w-]* you control to its owner's hand|Return ~ to its owner's hand|Exile ~|Exile (?!X )\w+ cards from your graveyard|Discard an? (?:land|creature|artifact|enchantment|instant|sorcery) card|Discard a card|Pay \d+ life|Pay (?:\{E\})+|Pay \w+ \{E\}|Blight \d+|Tap (?:an|another) untapped creature you control|Tap (?:two|three|four|five|six|seven|eight|nine|ten) untapped creatures you control|Tap (?:two|three|four|five|six|seven|eight|nine|ten) untapped [A-Z][a-z]+s you control|Remove (?:\d+|\w+) (?:[\w+\/-]+ )?counters? from ~(?: and sacrifice it)?|Put an? [\w+\/-]+ counter on ~/
        # "Sacrifice two artifacts" is "Sacrifice an artifact" paid twice.
        TWO = /Sacrifice two (?<type>[a-zA-Z-]+)/
        # A mana cost with {X} ("{X}{X}", "{X}{G}"): only here, where X is bound to the ability's X (see .parse).
        X_COST = /(?:\{(?:\d+|[WUBRGC])\})*\{X\}(?:\{(?:X|\d+|[WUBRGC]|[WUBRG]\/[WUBRG])\})*/
        LINE = /\A(?<costs>(?:#{X_COST}|#{COST})(?:, (?:#{X_COST}|#{COST}))*): (?<effects>.+?)(?: This ability costs (?<less>(?:\{[^}]+\})+) less to activate (?:if (?<less_if>[^.]+)|for each (?<less_each>[^.]+))\.)?(?<sorcery> Activate only as a sorcery\.)?(?<once> Activate only once each turn\.)?(?<ever> Activate only once\.)?(?: Activate only (?:if (?<only_if>[^.]+)|(?<during_turn>during your turn))\.)?\z/
        # "~ becomes a Werewolf. Put two +1/+1 counters on it and ...": "it" is ~, since nothing was targeted.
        BECOMES_THEN_IT = /\A(?<becomes>~ becomes an? [A-Z][\w-]*\. )(?<rest>.*)\z/

        # "Outlast {W}" is "{W}, {T}: Put a +1/+1 counter on this creature. Activate only as a sorcery."
        OUTLAST = /\AOutlast (?<cost>(?:\{[^}]+\})+)\z/

        # LINE matched against the line, after Outlast and "Sacrifice two X" are rewritten.
        def self.match(line)
          line = "#{$~[:cost]}, {T}: Put a +1/+1 counter on ~. Activate only as a sorcery." if OUTLAST.match(line)
          LINE.match(expand_sacrifice_two(line))
        end

        # "Sacrifice two artifacts" -> "Sacrifice an artifact, Sacrifice an artifact".
        def self.expand_sacrifice_two(line)
          line.sub(TWO) do
            type = $~[:type].delete_suffix("s")
            single = "Sacrifice #{type.match?(/\A[aeiouAEIOU]/) ? 'an' : 'a'} #{type}"
            "#{single}, #{single}"
          end
        end

        def self.parse(line)
          return unless (m = match(line))
          return if GraveyardActivatedAbility::EFFECT.match?(m[:effects]) # works from the graveyard: that rule's

          only_text = m[:during_turn] ? "it's your turn" : m[:only_if]
          only_if = Condition.parse(only_text) if only_text
          return if only_text && !only_if

          # "This ability costs {4}{B} less to activate if you've drawn three or more cards this turn."
          # "... {1} less to activate for each other artifact you control." scales the reduction by that count.
          if m[:less]
            less = Costs::Parsers::Mana.parse(m[:less]).transform_values(&:-@)
            if m[:less_each]
              count = Count.parse(m[:less_each], this: "source") or return
              less = less.transform_values { "-> { #{_1} * (#{count}) }" }
              less_if = "true"
            else
              less_if = Condition.parse(m[:less_if]) or return
              less = less.transform_values(&:to_s)
            end
          end

          # "Remove two +1/+1 counters from ~: It gets +4/+4 until end of turn." / "He gains indestructible ...": an
          # effect that opens with a pronoun has nothing before it to refer to but ~.
          effects = m[:effects].sub(/\A(?:It|He|She) (?=[a-z])/, "~ ")
          if (becomes = BECOMES_THEN_IT.match(effects)) && !effects.include?("target")
            effects = becomes[:becomes] + becomes[:rest].gsub(/\bon it\b/, "on ~")
          end
          # "~ gains indestructible until end of turn. Tap it.": with no target, "it" is ~.
          effects = effects.gsub(/\bTap it\b/, "Tap ~") if !effects.include?("target") && effects.start_with?("~")
          # "Put two +1/+1 counters on ~. Then you may have it become a 0/0 Elemental creature ...": "it" is ~.
          effects = effects.gsub(/\bhave it become\b/, "have ~ become") unless effects.include?("target")
          # "{X}{X}, {T}, Sacrifice ~: Create X Treasure tokens.": X is the ability's X (`resolve!(value_for_x:)`).
          x_cost = m[:costs].include?("{X}")
          effect_list = (x_cost ? Number.with_x("value_for_x") { EffectList.parse(effects) } : EffectList.parse(effects)) or return
          # X is only in scope in the ability's own `resolve!`: not in a choice class (scry, "you may", a target
          # chosen later), nor in `target_choices` ("Target creature with power X or less", checked before X
          # reaches the ability).
          if x_cost && effect_list.spell_source(this: "source", x: true).sub(/^def resolve!.*?^end\n/m, "").include?("value_for_x")
            raise UnsupportedCard, "X outside an activated ability's resolve! is not supported"
          end
          m[:costs].scan(/Remove \w+ (?:([\w+\/-]+) )?counters? from/) { Magic::Counters[($1 || "-1/-1").downcase] } # raises for an unknown counter type
          m[:costs].scan(/Put an? ([\w+\/-]+) counter on/) { Magic::Counters[$1.downcase] }
          new(costs: costs(m[:costs]), effect_list:, sorcery_speed: !m[:sorcery].nil?, once_each_turn: !m[:once].nil?, only_if:, once_ever: !m[:ever].nil?, less:, less_if:)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        # "Remove three quest counters from ~ and sacrifice it" is two costs.
        def self.costs(text)
          text.gsub(" and sacrifice it", ", Sacrifice ~")
              .gsub(/Pay (\w+) \{E\}/) { "Pay #{'{E}' * Number.parse($1)}" }
              .gsub(/Remove (\w+) (?:([\w+\/-]+) )?counters? from/) { "Remove #{Number.parse($1)} #{$2 || '-1/-1'} counters from" }
              .gsub("~", "{this}")
        end

        def initialize(costs:, effect_list:, sorcery_speed:, once_each_turn: false, only_if: nil, once_ever: false, less: nil, less_if: nil) = super

        def kinds = PERMANENT_KINDS
        def hook = :activated_abilities
        def class_base_name = "ActivatedAbility"

        def class_source(name)
          body = ["costs #{costs.inspect}\n"]
          body << "costs_less(#{less.map { |color, amount| "#{color}: #{amount}" }.join(', ')}) { #{less_if} }\n" if less
          body << "once_each_turn\n" if once_each_turn
          body << "activate_only_once\n" if once_ever
          body << "activate_only_as_sorcery\n" if sorcery_speed
          body << "def requirements_met?\n  #{only_if}\nend\n" if only_if
          # {X}: `resolve!` takes `value_for_x:` even when only a lambda reads it (Citanul Flute's search filter).
          body << effect_list.spell_source(this: "source", x: costs.include?("{X}"))
          "class #{name} < Magic::ActivatedAbility\n#{body.join("\n").gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
